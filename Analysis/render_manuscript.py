"""Build the editable paper from Manuscript/article.md (requires python-docx)."""

import re
import sys
from pathlib import Path

from docx import Document
from docx.enum.style import WD_STYLE_TYPE
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.opc.constants import RELATIONSHIP_TYPE
from docx.shared import Inches, Pt, RGBColor


PAPER = Path(__file__).resolve().parents[1] / "Manuscript" / "article.md"
BODY_FONT = "Times New Roman"
HEADING_FONT = "Georgia"
WIDTH = 6.5
INLINE = re.compile(r"(\*\*.+?\*\*|\*[^*]+?\*|\[[^\]]+\]\(https?://[^\s]+?\)(?=[\s.,;:]|$))")
IMAGE = re.compile(r"!\[([^\]]*)\]\(([^)]+)\)")


def add_style(doc, name, font, size, before=0, after=0, bold=False, italic=False):
    if name not in doc.styles:
        doc.styles.add_style(name, WD_STYLE_TYPE.PARAGRAPH)
    style = doc.styles[name]
    style.font.name = font
    fonts = style.element.get_or_add_rPr().find(qn("w:rFonts"))
    for attribute in ("asciiTheme", "hAnsiTheme", "eastAsiaTheme", "cstheme"):
        fonts.attrib.pop(qn("w:" + attribute), None)
    style.font.size = Pt(size)
    style.font.bold = bold
    style.font.italic = italic
    style.font.color.rgb = RGBColor.from_string("171717")
    style.paragraph_format.space_before = Pt(before)
    style.paragraph_format.space_after = Pt(after)
    style.paragraph_format.widow_control = True
    return style.paragraph_format


def configure_document():
    doc = Document()
    s = doc.sections[0]
    s.page_height, s.page_width = Inches(11), Inches(8.5)
    s.left_margin = s.right_margin = Inches(1)
    s.top_margin, s.bottom_margin = Inches(.88), Inches(.82)
    s.footer_distance = Inches(.40)
    body = add_style(doc, "Normal", BODY_FONT, 11.5, after=6)
    body.line_spacing = 1.1
    title = add_style(doc, "Title", HEADING_FONT, 25, before=6, after=11, bold=True)
    title.line_spacing, title.keep_with_next = 1.08, True
    # Word's default Title style carries a decorative paragraph rule.
    title_pr = doc.styles["Title"].element.get_or_add_pPr()
    for border in title_pr.findall(qn("w:pBdr")):
        title_pr.remove(border)
    for level, size in (("Heading 1", 15), ("Heading 2", 13)):
        st = add_style(doc, level, HEADING_FONT, size, before=14, after=5.5, bold=True)
        st.line_spacing, st.keep_with_next = 1.09, True
    st = add_style(doc, "Manuscript Author", BODY_FONT, 13, after=10)
    st.keep_with_next = True
    st = add_style(doc, "Manuscript Abstract", BODY_FONT, 11.5, after=8)
    st.line_spacing = 1.13
    st = add_style(doc, "Exhibit Caption", HEADING_FONT, 10.5, before=8, after=5, bold=True)
    st.keep_with_next, st.keep_together = True, True
    st = add_style(doc, "Exhibit Note", BODY_FONT, 10, before=5, after=9)
    st.line_spacing, st.keep_together = 1.08, True
    st = add_style(doc, "Exhibit Image", BODY_FONT, 10)
    st.keep_with_next, st.alignment = True, WD_ALIGN_PARAGRAPH.CENTER
    st = add_style(doc, "Table Text", BODY_FONT, 10, before=1.5, after=1.5)
    st.line_spacing = 1.05
    st = add_style(doc, "Works Cited Entry", BODY_FONT, 11, after=4)
    st.left_indent, st.first_line_indent = Inches(.23), Inches(-.23)
    st.line_spacing, st.keep_together = 1.08, True
    footer = s.footer.paragraphs[0]
    footer.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = footer.add_run()
    run.font.name, run.font.size = BODY_FONT, Pt(10)
    field = OxmlElement("w:fldSimple")
    field.set(qn("w:instr"), "PAGE")
    run._r.addnext(field)
    return doc


def hyperlink(paragraph, label, url):
    link = OxmlElement("w:hyperlink")
    rel_id = paragraph.part.relate_to(url, RELATIONSHIP_TYPE.HYPERLINK, is_external=True)
    link.set(qn("r:id"), rel_id)
    run = paragraph.add_run(label)
    run.font.color.rgb = RGBColor.from_string("284C69")
    run.underline = True
    link.append(run._r)
    paragraph._p.append(link)


def inline(paragraph, text):
    for part in INLINE.split(text):
        if part.startswith("**") and part.endswith("**"):
            paragraph.add_run(part[2:-2]).bold = True
        elif part.startswith("*") and part.endswith("*"):
            paragraph.add_run(part[1:-1]).italic = True
        elif part.startswith("[") and "](" in part and part.endswith(")"):
            label, url = part[1:-1].split("](", 1)
            hyperlink(paragraph, label, url)
        elif part:
            paragraph.add_run(part)


def horizontal_rule(cells, edge, size):
    for cell in cells:
        pr = cell._tc.get_or_add_tcPr()
        borders = pr.find(qn("w:tcBorders"))
        if borders is None:
            borders = OxmlElement("w:tcBorders")
            pr.append(borders)
        line = OxmlElement("w:" + edge)
        for k, v in {"val": "single", "sz": str(size), "color": "53616A"}.items():
            line.set(qn("w:" + k), v)
        borders.append(line)


def add_table(doc, lines):
    rows = [[v.strip() for v in line.strip("|").split("|")] for line in lines]
    rows = [row for row in rows if not all(re.fullmatch(r":?-+:?", v) for v in row)]
    n = len(rows[0])
    if any(len(r) != n for r in rows):
        raise ValueError("Inconsistent number of columns in Markdown table")
    widths = {4: [2.35, .78, 1.55, 1.82], 5: [1.67, 1.20, 1.20, 1.21, 1.22]}.get(n, [WIDTH / n] * n)
    if rows[0][0] == "Variable":
        widths = [1.24, 2.58, 2.68]
    if rows[0][0] == "Stage":
        widths = [2.33, 1.34, 2.83]
    if rows[0][0] == "Capability ratio":
        widths = [1.52, 1.5, 1.76, 1.72]
    if rows[0][0] == "History compared with ATOP’s coded threat":
        widths = [3.46, 1.47, 1.57]
    table = doc.add_table(rows=len(rows), cols=n)
    table.alignment, table.autofit = WD_TABLE_ALIGNMENT.CENTER, False
    for col, width in zip(table.columns, widths):
        col.width = Inches(width)
    for index, (row, values) in enumerate(zip(table.rows, rows)):
        row_pr = row._tr.get_or_add_trPr()
        row_pr.append(OxmlElement("w:cantSplit"))
        if index == 0:
            row_pr.append(OxmlElement("w:tblHeader"))
        for j, (cell, value) in enumerate(zip(row.cells, values)):
            cell.width = Inches(widths[j])
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            para = cell.paragraphs[0]
            para.style = "Table Text"
            if j > 0 and rows[0][0] not in ("Variable", "Stage"):
                para.alignment = WD_ALIGN_PARAGRAPH.CENTER
            # Keep these small result tables and their adjacent notes together.
            para.paragraph_format.keep_with_next = True
            if "<br>" in value or "<br/>" in value:
                value = re.sub(r"<br\s*/?>", "\n", value)
            elif j and index and re.match(r"^[\d.−-]+\s+\[", value):
                value = value.replace(" [", "\n[", 1)
            inline(para, value)
            if index == 0:
                for run in para.runs:
                    run.bold = True
    horizontal_rule(table.rows[0].cells, "top", 8)
    horizontal_rule(table.rows[0].cells, "bottom", 4)
    horizontal_rule(table.rows[-1].cells, "bottom", 8)


def build(source):
    doc = configure_document()
    body = source.read_text(encoding="utf-8").strip()
    blocks = re.split(r"\n\s*\n", body)
    section, needs_author = "", False
    for block in blocks:
        text = re.sub(r"\s*\n\s*", " ", block.strip())
        if text.startswith("# "):
            title = text[2:]
            doc.add_paragraph(title, "Title")
            doc.core_properties.title = title
            needs_author = True
        elif needs_author:
            doc.add_paragraph(text, "Manuscript Author")
            doc.core_properties.author = text
            needs_author = False
        elif text.startswith(("## ", "### ")):
            mark, section_name = text.split(" ", 1)
            if len(mark) == 2:
                section = section_name
            doc.add_heading(section_name, level=len(mark) - 1)
        elif block.lstrip().startswith("|"):
            add_table(doc, block.strip().splitlines())
        elif re.match(r"^\*\*(Figure|Table) \d", text):
            doc.add_paragraph(text.strip("*"), "Exhibit Caption")
        elif IMAGE.fullmatch(text):
            alt, name = IMAGE.fullmatch(text).groups()
            paragraph = doc.add_paragraph(style="Exhibit Image")
            image = paragraph.add_run().add_picture(str(source.parent / name), width=Inches(WIDTH))
            image._inline.docPr.set("descr", alt)
        elif text.startswith("*Note.") and text.endswith("*"):
            p = doc.add_paragraph(style="Exhibit Note")
            p.add_run("Note. ").italic = True
            inline(p, text[6:-1].strip())
        else:
            style = {"Abstract": "Manuscript Abstract", "References": "Works Cited Entry"}.get(section, "Normal")
            inline(doc.add_paragraph(style=style), text)
    doc.core_properties.keywords = "alliance treaties, asymmetry, defense obligations"
    doc.save(source.with_suffix(".docx"))


if __name__ == "__main__":
    build(Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else PAPER)
