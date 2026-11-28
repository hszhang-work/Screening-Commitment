# Treaty data dictionary

One row in `treaties.csv` represents the initial phase of a public bilateral treaty. ATOP dates refer to signature. The table includes agreements coded by Benson as deterrent, with an exact ATOP phase and start-year match, a stronger member with positive national capability at least twice that of the weaker member in the preceding year, and a defense obligation for the stronger member. These are observed agreements among signatories. The table contains no choice set of rejected partners. Fields with the value NA indicate unavailable observations.

| Field | Definition |
|---|---|
| atop_id, phase, year | ATOP agreement identifier, phase (0 for single-phase agreements, 1 for the first of several phases) and year of signature. |
| patron_cow, client_cow | Correlates of War country codes. Roles follow the previous-year Composite Index of National Capability (CINC). The stronger member must have a defense obligation. |
| ratio, log_ratio | Previous-year patron CINC divided by client CINC, and its natural logarithm. |
| y1_conditions | The stronger signatory’s ATOP 5.1 member-record DEFCON on entry, conditional on DEFENSE = 1. One for any additional adversary (DEFCOADV), geographic (DEFCOLOC), ongoing conflict (DEFCOCON), numerical (DEFCONUM), specific demands (DEFCODEM), or nonprovocation (DEFCONPR) restriction. Zero means no restriction recorded in these categories. |
| y2_discretion | Benson's agreement-level indicator of discretionary military intervention. The published coding does not assign discretion separately to each signatory. Zero means this feature was not coded. This indicator does not measure the perceived probability of intervention. |
| cond_adversary, cond_geography, cond_unprovoked | Stronger member's ATOP DEFCOADV, DEFCOLOC and DEFCONPR indicators. They can overlap. DEFCON also summarizes other conditions. |
| post1945, trend_decades | 1 for signature in 1946 or later, and (year – 1900) divided by 10. |
| dyad | Sorted pair of country codes separated by a slash. |
| x_prior | 1 if at least one different bilateral ATOP agreement with a defense or security consultation obligation existed for the same two members during any of the calendar years t−10 through t−1. The prior obligation may apply to either party. Zero means no qualifying recorded agreement. |
| prior_atop_ids | Distinct ATOP agreement IDs behind x_prior. Multiple IDs are separated by vertical bars. An empty string means no qualifying prior agreement. |
| prior_at_tminus11 | Same agreement criterion evaluated in t−11, before the ten-year exposure window. Identifies continuing relationships at the start of the design audit. |
| log_ratio_tminus11 | Natural logarithm of the signatory classified as patron at t−1's CINC divided by the client's CINC at t−11. Missing if either value is unavailable or nonpositive. |
| client_state_years10 | Number of calendar years t−10 through t−1 for which COW NMC contains a row for the client. |
| trigger10 | For agreements with all ten calendar years in ICB v16 (1918–2021), 1 if ICB1's system-level TRIGENT singles out the client's numeric country code in a crisis beginning during that period. Zero when no such case appears. The earliest affected actor's crisis onset is the reference event. Triggers can be nonviolent. Internal, non-state and multi-actor triggers (995–997) are not attributed to a single country. No retrospective attribution to successors or to coalition members. |
| direct_violence10 | Same rule as trigger10, further requiring BREAK = 9 (violent act). |
| trigger_crisno | Distinct ICB crisis numbers behind trigger10. An empty string within coverage means no matching attributed trigger. |

The 1998 final signature in the main sample puts ICB v16's placeholder record for the 2022 Russian invasion of Ukraine (crisis 510, missing trigger year) outside the risk windows. Calendar-year matching excludes the signature year to preserve temporal order. A new or reconstituted state can have fewer years at risk within an otherwise covered ten-year calendar window. The complete-client-history check addresses this using the NMC country-year records.

## Expanded treaty population

[`eligible_treaties.csv`](eligible_treaties.csv) starts from ATOP first-phase public bilateral agreements under which the stronger state has a defense obligation. Both signatories must have positive preceding-year CINC and the larger value must be at least 1.5 times the smaller. There are 138 agreements signed during 1832–2010, including 122 qualifying Benson matches. Requiring a ratio of at least 2 leaves 120 ATOP agreements, of which 108 are in the main matched sample. The broader ATOP-only analysis estimates scope for eligible agreements without assuming an intervention-discretion value for the rest.

| Additional field | Definition |
|---|---|
| benson_deterrent | 1 when a Benson row matches the exact ATOP phase and signature year and at least one deterrent code is affirmative. 0 otherwise, including both unmatched rows and matches outside the deterrent definition. |
| y2_discretion in the expanded file | 0 or 1 only for eligible Benson deterrent matches. NA means the intervention measure was not assessed for this analysis. Y₁ remains observed for all 138 agreements. |
| prior5, prior15 | Same distinct bilateral defense/consultation agreement and overlap criteria as x_prior, applied to t−5 through t−1 or t−15 through t−1. The ten-year version is x_prior. |
| trigger5, trigger15 | Same unique state attribution as trigger10, applied over the five or fifteen complete preceding calendar years. NA means the chosen window extends beyond the ICB calendar. Zero requires full calendar coverage and no qualifying trigger. |

[`population_sensitivity.csv`](../Output/population_sensitivity.csv) distinguishes matched treaties from the broader ATOP scope sample. The window comparisons use a fixed population. For trigger estimates that population must support the entire fifteen-year ICB window.

## Historical controls

[`historical_controls.csv`](historical_controls.csv) and [`polity_lags.csv`](polity_lags.csv) each join one-to-one to the 108 main treaties on atop_id. The geographic proximity, neighborhood, spending and regime fields refer to lag_year, the last full calendar year before signature. The CEPII pair distance uses a fixed reference geography. Blank numeric fields in the supplementary CSVs indicate missing values. The [source checksums](historical_control_sources.csv) identify the contiguity, NMC and distance files.

The [historical control dictionary](historical_control_dictionary.md) documents the binary homeland-neighbor indicator, the number of other neighbors, the patron’s share of reported military expenditure and CEPII’s population-weighted distance, including the log transformations and territorial exclusions.

In `polity_lags.csv`, `patron_polity_ccode` and `client_polity_ccode` identify the members in Polity5. The two `polity2` fields are their revised regime scores in the preceding year. When both scores are observed, `joint_democracy` is one when both are at least +6, otherwise zero. The control comparisons also calculate the earlier draft’s strictly greater than +6 rule.

[Control coverage and event counts](../Output/control_coverage.csv) · [Matching balance](../Output/crisis_match_balance.csv) · [Hierarchical model diagnostics](../Output/hierarchical_diagnostics.csv)

## Earlier shared crisis opponents

The [opponent history register](shared_opponent_history.csv) covers every agreement in the ten-year ICB sample. For a treaty signed in year *t*, the register uses ICB dyad-years from *t*−15 through *t*−11. These five years end before the first year used for `trigger10`. Each signatory must appear opposite the same third state in an ICB crisis dyad during the five-year window. The encounters can come from different crises. Both states in each underlying crisis dyad must have a COW National Material Capabilities row in the year of the encounter. The two signatories cannot count as each other's third state. An ICB dyad identifies a hostile interaction, and either party could have acted first. [ICB dyadic data and documentation](https://sites.duke.edu/icbdata/data-collections/)

`joint_state_years` is the number of window years in which both signatories have COW state records. `history_status` distinguishes a documented shared opponent, no documented match with five jointly observed state-years, and no documented match with fewer than five. This preserves observations for newly independent states. `shared_state_codes` lists exact third-state codes. Each entry in `patron_trace` and `client_trace` gives the opponent code, ICB crisis number and first qualifying observed dyad-year for that signatory and crisis, separated by slashes. A vertical bar separates entries.

Run `Rscript Analysis/check_prior_shared_opponents.R` to reproduce the [paired sensitivity estimates](../Output/shared_opponent_sensitivity.csv). To rebuild the register, append paths to `icbdy_v16.csv` (MD5 `139d15e3060166fc130d632c3d4335a8`) and `NMC-60-abridged.csv`. The model compares the focal specification with one adding the three-level history factor on the same 93 treaties. Its intervals come from the penalized profile likelihood. It captures an established shared opponent. New threats, threats faced only by the client, and which threats negotiators had in mind remain outside its reach.

## Raw inputs

The repository carries the constructed sample. Original distributions can be obtained from the respective projects. The raw-file rebuild takes two ATOP tables, one NMC table, the Benson agreement file and the ICB1 table. The exact filenames and MD5 checksums used for this version are in `source_checksums.csv`. The flow from Benson's historical records to each analytic sample is in `sample_flow.csv`.

- Alliance Treaty Obligations and Provisions (ATOP), version 5.1, phase and member tables. [ATOP data](https://www.atopdata.org/)
- Correlates of War, National Material Capabilities (NMC), version 6.0, abridged file. [NMC data](https://correlatesofwar.org/data-sets/national-material-capabilities/)
- Brett V. Benson (2012), *Constructing International Security*. Chapter 2 replication archive, agreement_data.dta. [Author's replication materials](https://my.vanderbilt.edu/brettbenson/publications/)
- International Crisis Behavior (ICB), version 16, system-level ICB1 data. [ICB data and codebook](https://sites.duke.edu/icbdata/data-collections/)
