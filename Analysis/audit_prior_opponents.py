"""Compare treaty targets with the client's previous third-state crisis opponents.

Usage: python3 Analysis/audit_prior_opponents.py ATOP_CSV_DIRECTORY ICB_V16_DIRECTORY

The universe for this descriptive audit is the patron's DEFCOADV-positive
treaties in the paper's ICB-covered sample. STATTHR1/2 describe the agreement.
The text register therefore identifies the relevant assistance provision. Only
literal numerical state identities count. Germany and West Germany remain
distinct. Generic classes and forces aligned with a state are never expanded.
The ten complete calendar years before signature match the paper's exposure.
ICB dyad-year, system crisis onset, and dyad onset are reported separately.
Actor-level records distinguish a country recorded without a third-party dyad
from a country with no recorded crisis actor onset. Denominators are treaties,
so an ICB episode can supply evidence for more than one agreement.
"""
import argparse
import csv
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read_rows(path):
    with path.open(encoding="utf-8-sig", newline="") as source:
        return list(csv.DictReader(source))


def pack(values):
    return "|".join(map(str, sorted(set(values))))


def save(filename, rows):
    with (ROOT / "Output" / filename).open("w", newline="", encoding="utf-8") as dest:
        writer = csv.DictWriter(dest, fieldnames=rows[0].keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def audit(atop_dir, icb_dir):
    phases = {(r["atopid"], r["phase"]): r for r in read_rows(atop_dir / "atop5_1aph.csv")}
    members = {(r["atopid"], r["phase"], r["yrent"], r["member"]): r
               for r in read_rows(atop_dir / "atop5_1m.csv")}
    crises = {r["crisno"]: r for r in read_rows(icb_dir / "icb1v16.csv") if r["crisno"]}
    actors = read_rows(icb_dir / "icb2v16.csv")
    dyads = read_rows(icb_dir / "icbdy_v16.csv")
    treaties = [r for r in read_rows(ROOT / "Data/treaties.csv") if r["trigger10"] in ("0", "1")]
    eligible = [r for r in treaties if r["cond_adversary"] == "1"]
    narrow = {r["atop_id"]: r for r in read_rows(ROOT / "Output/threat_target_audit.csv")}
    extra = {r["atop_id"]: r for r in read_rows(ROOT / "Data/other_adversary_clause_sources.csv")}
    assert not narrow.keys() & extra.keys()
    annotations = {**narrow, **extra}
    assert set(annotations) == {r["atop_id"] for r in eligible}
    summaries, episodes = [], []
    for t in eligible:
        treaty_id, phase, patron, client = (t[k] for k in ("atop_id", "phase", "patron_cow", "client_cow"))
        year = int(t["year"])
        def within(value):
            return bool(value) and year - 10 <= int(value) < year

        p = phases[treaty_id, phase]
        member = members[treaty_id, phase, t["year"], patron]
        assert member["defense"] == member["defcoadv"] == "1"
        named_fields = [p[k] for k in ("statthr1", "statthr2")]
        named = {int(v) for v in named_fields if v and int(v) > 0}
        assert all(member[k] == p[k] for k in ("specthrt", "statthr1", "statthr2"))
        # Read both dyad orientations and exclude the prospective patron.
        actor_ids = {int(r["crisno"]) for r in actors if r["cracid"] == client and within(r["yrtrig"])}
        observed = {}
        for d in dyads:
            sides = (d["statea"], d["stateb"])
            if client not in sides or not within(d["year"]):
                continue
            opponent = sides[1 - sides.index(client)]
            label = d["nameb"] if client == sides[0] else d["namea"]
            if opponent in (patron, client):
                continue
            key = (int(d["crisno"]), int(opponent))
            e = observed.setdefault(key, {"opponent_label": label, "years": set(), "dyad_onsets": set()})
            e["years"].add(int(d["year"]))
            if d["trgyrdy"]:
                e["dyad_onsets"].add(int(d["trgyrdy"]))

        any_matches, system_matches, dyad_matches, triggered_matches = set(), set(), set(), set()
        trigger_ids = {int(v) for v in t["trigger_crisno"].split("|") if v}
        for (crisis, opponent), e in sorted(observed.items()):
            icb = crises[str(crisis)]
            system_in_window = within(icb["yrtrig"])
            dyad_in_window = any(within(y) for y in e["dyad_onsets"])
            exact = opponent in named
            if exact:
                any_matches.add(crisis)
                if system_in_window:
                    system_matches.add(crisis)
                if dyad_in_window:
                    dyad_matches.add(crisis)
                if crisis in trigger_ids:
                    triggered_matches.add(crisis)
            episodes.append(dict(atop_id=treaty_id, signature_year=year, patron_cow=patron, client_cow=client,
                                 crisis_id=crisis, crisis_title=icb["crisname"], opponent_cow=opponent,
                                 opponent_label=e["opponent_label"], crisis_onset_year=icb["yrtrig"],
                                 dyad_onset_years=pack(e["dyad_onsets"]), prior_icb_dyad_years=pack(e["years"]),
                                 client_triggered_this_episode=int(crisis in trigger_ids),
                                 exact_atop_state_match=int(exact) if named else ""))
        assert not triggered_matches  # Independently reproduces the prior narrow text audit.
        source = annotations[treaty_id]
        if not named:
            status = "no ATOP state name" if all(v == "0" for v in named_fields) else "missing ATOP threat code"
        elif any_matches:
            status = "exact recorded overlap"
        elif not observed:
            status = "no eligible ICB third-party dyad-year"
        else:
            status = "different recorded states"
        summaries.append(dict(
            atop_id=treaty_id, signature_year=year, dyad=source["dyad"], patron_cow=patron,
            client_cow=client, client_trigger10=t["trigger10"], client_trigger_crises=t["trigger_crisno"],
            patron_defcoadv=1, atop_specthrt=p["specthrt"], atop_statthr1=p["statthr1"], atop_statthr2=p["statthr2"],
            assistance_target_in_source=source["treaty_named_threat"], prior_icb_actor_onset_ids=pack(actor_ids),
            prior_icb_thirdparty_codes=pack(opponent for _, opponent in observed),
            prior_icb_thirdparty_crisis_ids=pack(crisis for crisis, _ in observed),
            matched_ids_any_prior_dyad_year=pack(any_matches), matched_ids_system_onset=pack(system_matches),
            matched_ids_dyad_onset=pack(dyad_matches), matched_ids_client_triggered=pack(triggered_matches),
            audit_status=status, source_location=source["location"], source_url=source["primary_source_url"],
            clause_note=source.get("target_reading", "")))
    assert len(treaties) == 93 and len(summaries) == 23
    save("prior_opponent_treaty_audit.csv", summaries)
    save("prior_opponent_crisis_dyads.csv", episodes)
    print("Treaties by trigger and audit outcome:", Counter((r["client_trigger10"], r["audit_status"]) for r in summaries))
    for k in ("matched_ids_any_prior_dyad_year", "matched_ids_system_onset", "matched_ids_dyad_onset"):
        print(k, Counter(r["client_trigger10"] for r in summaries if r[k]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("atop_dir", type=Path)
    parser.add_argument("icb_dir", type=Path)
    args = parser.parse_args()
    audit(args.atop_dir, args.icb_dir)
