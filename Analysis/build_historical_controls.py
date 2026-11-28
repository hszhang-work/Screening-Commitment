"""Rebuild historical controls. Arguments: contdird.csv NMC-60-abridged.csv dist_cepii.xls.
The first two controls use dated COW homelands. CEPII distw is a separate static
postwar sensitivity limited to countries with a corresponding geography.
Run from the repository root with Python 3 and xlrd.
"""
import csv
import hashlib
import math
import sys
from collections import defaultdict
from pathlib import Path

import xlrd

if len(sys.argv) != 4:
    raise SystemExit(__doc__)
border_file, nmc_file, distance_file = map(Path, sys.argv[1:])

def read_csv(path):
    with Path(path).open(encoding="utf-8-sig") as file:
        return list(csv.DictReader(file))

def write_csv(path, records):
    with Path(path).open("w", encoding="utf-8", newline="") as file:
        out = csv.DictWriter(file, fieldnames=list(records[0]))
        out.writeheader()
        out.writerows(records)

treaties = read_csv("Data/treaties.csv")
neighbors = defaultdict(set)
for r in read_csv(border_file):
    if int(r["conttype"]) <= 3:
        a, b, y = (int(r[k]) for k in ("state1no","state2no","year"))
        neighbors[a, y].add(b)
        neighbors[b, y].add(a)
nmc_rows = read_csv(nmc_file)
nmc = {(int(r["ccode"]),int(r["year"])):r for r in nmc_rows}
assert len(nmc) == len(nmc_rows)
# SUM of reporting states' spending in each year. NMC switches historical units
# from sterling to dollars. Within-year shares cancel that common unit change.
annual_spend = defaultdict(int)
for r in nmc_rows:
    m = int(r["milex"])
    if m >= 0:
        annual_spend[int(r["year"])] += m

# CEPII's original 2004 vintage uses ROM, ZAR and other historical ISO labels.
# CEPII has no USSR, East/West Germany, Czechoslovakia or federal Yugoslavia.
iso = {
    2:"USA",20:"CAN",40:"CUB",95:"PAN",100:"COL",130:"ECU",135:"PER",145:"BOL",
    200:"GBR",211:"BEL",220:"FRA",230:"ESP",235:"PRT",255:"DEU",290:"POL",
    310:"HUN",325:"ITA",338:"MLT",339:"ALB",355:"BGR",360:"ROM",365:"RUS",
    366:"EST",367:"LVA",368:"LTU",371:"ARM",373:"AZE",375:"FIN",420:"GMB",
    433:"SEN",436:"NER",438:"GIN",450:"LBR",482:"CAF",483:"TCD",490:"ZAR",
    530:"ETH",560:"ZAF",581:"COM",615:"DZA",616:"TUN",620:"LBY",625:"SDN",
    630:"IRN",640:"TUR",645:"IRQ",651:"EGY",652:"SYR",660:"LBN",663:"JOR",
    666:"ISR",670:"SAU",692:"BHR",700:"AFG",701:"TKM",702:"TJK",703:"KGZ",
    704:"UZB",705:"KAZ",710:"CHN",712:"MNG",713:"TWN",731:"PRK",732:"KOR",
    740:"JPN",770:"PAK",800:"THA",840:"PHL"
}
# Use single-country reference territories, avoiding prominent predecessor and
# partition mismatches. Other border and population changes remain possible.
earliest = {255:1991,365:1992,710:1950,713:1950,770:1972,530:1994,651:1962,652:1962}

def geography(cow, year):
    return iso.get(cow) if year >= max(1946,earliest.get(cow,0)) else None

sheet = xlrd.open_workbook(str(distance_file)).sheet_by_index(0)
fields = {v: i for i, v in enumerate(sheet.row_values(0))}
distance = {}
for i in range(1, sheet.nrows):
    r = sheet.row_values(i)
    distance[r[fields["iso_o"]],r[fields["iso_d"]]] = r[fields["distw"]]

output = []
for t in treaties:
    a, b, y = (int(t[k]) for k in ("patron_cow","client_cow","year"))
    lag = y-1
    assert (a,lag) in nmc and (b,lag) in nmc
    near = int(a in neighbors[b,lag])
    other_neighbors = len(neighbors[b,lag] - {a})
    aiso, biso = geography(a,lag), geography(b,lag)
    km = distance.get((aiso,biso))
    m = int(nmc[a,lag]["milex"])
    share = m / annual_spend[lag] if m > 0 else None
    output.append(dict(atop_id=t["atop_id"], lag_year=lag, nearby=near,
                       client_other_neighbors=other_neighbors,
                       log_other_neighbors=math.log1p(other_neighbors),
                       patron_spending_share=share, patron_log_spending_share=math.log(share) if share else None,
                       patron_cepii_iso=aiso,client_cepii_iso=biso, distw_km=km,
                       log_distw=math.log(km) if isinstance(km,float) and km>0 else None))
write_csv("Data/historical_controls.csv", output)
write_csv("Data/historical_control_sources.csv",
          [dict(file=p.name,md5=hashlib.md5(p.read_bytes()).hexdigest())
           for p in (border_file,nmc_file,distance_file)])
