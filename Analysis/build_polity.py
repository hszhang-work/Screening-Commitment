"""Optional raw rebuild: python3 Analysis/build_polity.py /path/to/p5v2018.xls
Requires xlrd. The packaged treaty-level scores reproduce the analysis without it.
"""
from pathlib import Path
import csv
import sys

import xlrd

if len(sys.argv) != 2:
    raise SystemExit("Provide the Polity5 annual p5v2018.xls file.")
sheet = xlrd.open_workbook(sys.argv[1]).sheet_by_name("p5v2018")
fields = {v: i for i, v in enumerate(sheet.row_values(0))}
scores = {}
for i in range(1, sheet.nrows):
    row = sheet.row_values(i)
    key = int(row[fields["ccode"]]), int(row[fields["year"]])
    if key in scores:
        raise ValueError(f"Duplicate Polity country-year {key}")
    value = row[fields["polity2"]]
    if isinstance(value, (int, float)) and -10 <= value <= 10:
        scores[key] = int(value)
    else:
        scores[key] = None

def polity_code(cow, year):
    # Before the 1867 compromise, COW's combined Austria-Hungary series
    # refers to the Austrian Empire; Polity files it under Austria, code 305.
    if cow == 300 and year < 1867:
        return 305
    return cow

with Path("Data/treaties.csv").open(encoding="utf-8") as stream:
    treaties = list(csv.DictReader(stream))
with Path("Data/polity_lags.csv").open("w", encoding="utf-8", newline="") as stream:
    out = csv.writer(stream)
    out.writerow(["atop_id","lag_year","patron_polity_ccode","client_polity_ccode",
                  "patron_polity2","client_polity2","joint_democracy"])
    for treaty in treaties:
        year = int(treaty["year"]) - 1
        p = polity_code(int(treaty["patron_cow"]), year)
        c = polity_code(int(treaty["client_cow"]), year)
        pscore, cscore = scores.get((p, year)), scores.get((c, year))
        joint = None if pscore is None or cscore is None else int(min(pscore, cscore) >= 6)
        out.writerow([treaty["atop_id"], year, p, c, pscore, cscore, joint])
