"""Compare named ATOP threats with the client's prior dyadic MIDs (version 4.03)."""

import argparse
import csv
from collections import defaultdict
from pathlib import Path


PROJECT = Path(__file__).resolve().parents[1]


def read_rows(path):
    with path.open(encoding="utf-8-sig", newline="") as source:
        return list(csv.DictReader(source))


def audit(phase_path, mid_path, output):
    treaties = read_rows(PROJECT / "Data/treaties.csv")
    phases = read_rows(phase_path)
    by_phase = {(p['atopid'], p['phase']): p for p in phases}
    if len(by_phase) != len(phases):
        raise ValueError('Duplicate ATOP agreement-phase key')

    # The source already supplies both orientations and one row per dispute-dyad-year.
    # Looking up only the client-first orientation avoids counting it twice.
    dispute_years = defaultdict(set)
    mids = read_rows(mid_path)
    years_observed = {int(m['year']) for m in mids}
    for m in mids:
        dispute_years[int(m['statea']), int(m['stateb']), int(m['year'])].add(
            (int(m['disno']), int(m['hihost'])))

    records = []
    for t in treaties:
        if t['trigger10'] not in ('0', '1') or t['cond_adversary'] != '1':
            continue
        p = by_phase[t['atop_id'], t['phase']]
        year = int(t['year'])
        window = range(year - 10, year)
        if not set(window).issubset(years_observed):
            raise ValueError(f'MID archive does not cover the calendar window for {t["atop_id"]}')
        names = [p[k].strip() for k in ('statthr1', 'statthr2')]
        if any(value in ('', 'NA') for value in names):
            raise ValueError(f'ATOP threat field unavailable for {t["atop_id"]}')
        patron, client = int(t['patron_cow']), int(t['client_cow'])
        threats = sorted({int(v) for v in names if int(v) > 0} - {patron, client})
        # Keep the state, dispute number and years, so repeated annual observations
        # are visible without turning one treaty into several positive cases.
        matches = defaultdict(set)
        levels = []
        for state in threats:
            for prior_year in window:
                for dispute, hostility in dispute_years.get((client, state, prior_year), ()):
                    matches[state, dispute].add(prior_year)
                    levels.append(hostility)
        trace = [f'{state}:{dispute}:' + ','.join(map(str, sorted(years)))
                 for (state, dispute), years in sorted(matches.items())]
        records.append(dict(atop_id=t['atop_id'], signature_year=year, patron_cow=patron,
                            client_cow=client, trigger10=t['trigger10'],
                            named_third_states='|'.join(map(str, threats)),
                            prior_mid_match=int(bool(matches)) if threats else '',
                            max_matched_hostility=max(levels) if levels else '',
                            prior_use_of_force_match=int(any(h in (4, 5) for h in levels))
                            if threats else '', state_dispute_years='|'.join(trace)))
    with output.open('w', encoding='utf-8', newline='') as dest:
        writer = csv.DictWriter(dest, fieldnames=records[0].keys(), lineterminator='\n')
        writer.writeheader()
        writer.writerows(records)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('phase_csv', type=Path)
    parser.add_argument('dyadic_mid_csv', type=Path)
    parser.add_argument('--output', type=Path, default=PROJECT / 'Output/prior_dispute_matches.csv')
    args = parser.parse_args()
    audit(args.phase_csv, args.dyadic_mid_csv, args.output)
