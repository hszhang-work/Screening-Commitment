# Prior Experience and the Terms of Defense in Asymmetric Alliances

This repository contains Hongsen Zhang’s empirical study of the terms of public bilateral defense commitments. The analytic file follows 108 initial agreements signed from 1832 to 1998. It distinguishes a limit on **which attacks are covered** from discretion over **whether military intervention follows**. Seven agreements have both features.

Read the [editable paper](Manuscript/article.docx), the [PDF](Manuscript/article.pdf), or the [Markdown manuscript](Manuscript/article.md). The [data dictionary](Data/data_dictionary.md) defines the sample, variables, and source versions.

## Reproduce the estimates and figures

Run these commands from the repository root, or open `Screening-Commitment.Rproj`. The original estimates use base R. The hierarchical models also require a C++17 compiler (set CXX if needed). The figure scripts use R’s built-in PNG device. The analysis was tested with R 4.6.2.

```sh
Rscript Analysis/run_models.R
Rscript Analysis/check_population.R
Rscript Analysis/check_democracy.R
Rscript Analysis/control_ladder.R
Rscript Analysis/match_crisis_histories.R
Rscript Analysis/check_history_influence.R
Rscript Analysis/run_hierarchical.R
Rscript Analysis/verify_hierarchical.R
Rscript Analysis/draw_figures.R
Rscript Analysis/draw_comparisons.R
```

For the original two figures alone, run `run_models.R` followed by `draw_figures.R`. The extended figures also read the control and hierarchical results. The independent Bayesian verification uses base R. The full analysis can run using the files supplied in `Data/`.

The scripts read the included [treaty-level data](Data/treaties.csv) and write to `Output/`. They fit Firth logistic models with penalized profile-likelihood intervals, linear probability models with separate patron- and client-clustered intervals, paired comparisons of the two outcomes, and exact within-patron comparisons. The design audit counts available treated and untreated cases before and after requiring pre-exposure information and common support. These observational comparisons concern states that signed agreements.

| Result | Estimate (95% interval) |
|---|---:|
| Prior bilateral defense or consultation agreement and intervention discretion, 108 treaties | Adjusted odds ratio 0.29 (0.03–1.31) |
| Prior client-attributed crisis trigger and defense conditions, 93 treaties | Adjusted odds ratio 9.55 (3.05–33.64) |
| Same trigger and military intervention discretion, 93 treaties | Adjusted odds ratio 1.73 (0.36–7.48) |
| Trigger and defense conditions, excluding agreements between two European states in 1945–49, 77 treaties | Adjusted odds ratio 4.75 (0.97–24.62) |

The first row counts prior agreements overlapping any of the ten full calendar years before signature. The ICB predictor uses a single state named as the trigger of a crisis during the same window. Countries can trigger crises through political or military actions. The public records do not directly measure a patron’s intention to test a client. In particular, repeated postwar treaty designs contribute to the observed association with scope conditions.

## Reconstruct the analytic file from the original data

The derived data are included. For a raw rebuild, obtain the [ATOP 5.1 phase and member CSVs](https://www.atopdata.org/), [COW National Material Capabilities version 6.0](https://correlatesofwar.org/data-sets/national-material-capabilities/), [Benson's chapter 2 replication archive](https://my.vanderbilt.edu/brettbenson/publications/), and [ICB v16](https://sites.duke.edu/icbdata/data-collections/). Extract the ZIP archives first. The R package `foreign` reads Benson's Stata file and comes with standard R installations. Replace `/path/to` below with the location of each distribution.

```sh
Rscript Analysis/build_data.R \
  '/path/to/ATOP 5.1 (.csv)' \
  '/path/to/NMC-60-abridged.csv' \
  '/path/to/agreement_data.dta' \
  '/path/to/icb1v16.csv'
Rscript Analysis/run_models.R
Rscript Analysis/draw_figures.R
```

The ATOP directory must contain `atop5_1aph.csv` and `atop5_1m.csv`. The build writes `Data/treaties.csv`, `Data/source_checksums.csv` and `Data/sample_flow.csv`. Checksums identify the exact source files used. The included study retains exact phase-and-year matches, public bilateral deterrent agreements, a preceding-year capability ratio of at least two to one, and a defense obligation on the stronger state.

To rebuild the larger ATOP population, run the following **after** the four-argument build above. The script validates the 108 overlapping agreements against the main file.

```sh
Rscript Analysis/build_data.R \
  '/path/to/ATOP 5.1 (.csv)' \
  '/path/to/NMC-60-abridged.csv' \
  '/path/to/agreement_data.dta' \
  '/path/to/icb1v16.csv' --expanded
```

To rebuild the historical covariates, use Python 3 with `xlrd` and the original [COW directed contiguity file](https://correlatesofwar.org/data-sets/direct-contiguity/), NMC file, and [CEPII GeoDist dyadic workbook](https://web.cepii.fr/CEPII/en/bdd_modele/bdd_modele_item.asp?id=6). The Polity rebuild is documented below. Both scripts read the existing main sample.

```sh
python3 Analysis/build_historical_controls.py \
  '/path/to/contdird.csv' \
  '/path/to/NMC-60-abridged.csv' \
  '/path/to/dist_cepii.xls'
```

## Extended analyses

| Question | Results and interpretation |
|---|---|
| What changes with a different capability cutoff, lookback or treaty population? | [Population comparisons](Output/population_sensitivity.csv). The larger ATOP population supports a defense-scope outcome for every included treaty. Intervention discretion requires a matched Benson deterrent agreement. |
| What changes when geography, spending, democracy or distance is added? | The [coefficient table](Output/control_ladder.csv) compares models on identical treaties within each block. The [coverage table](Output/control_coverage.csv) gives events, exposed treaties and dates. The [historical control dictionary](Data/historical_control_dictionary.md) documents timing, units and missingness. |
| Are historically comparable treaties available, and which historical episodes matter? | The [matching and influence note](Analysis/historical_comparisons.md) links each matched pair, balance diagnostic and group-deletion estimate. |
| How much does regularization matter with few events per patron? | The [hierarchical specification and verification](Analysis/hierarchical_methods.md) document priors, conditional odds ratios, standardized probability differences, chain diagnostics and predictive checks. See the [posterior diagnostics](Output/hierarchical_diagnostics.csv) and [independent numerical validation](Output/hierarchical_validation.csv). |

## Check the historical evidence

Two manually compiled research tables in `Output/` are preserved source annotations. The estimation and figure scripts leave them intact.

- [Treaty-text audit](Output/treaty_audit.csv). Source citations, article references, decision authority, verification status and interpretation for all 13 published discretion cases and three selected comparison agreements. The 1960 US–Japan treaty also illustrates how a substantive geographic boundary can be absent from the ATOP geographic-condition flag. The main models retain the published Benson coding.
- [Opponents in the specific client-triggered crises](Output/threat_target_audit.csv). None of the eleven agreements with both a client trigger and an adversary restriction names an opponent from the particular triggering episode. The script below checks the identities against the source register.
- [All previous crisis opponents](Output/prior_opponent_treaty_audit.csv) and [underlying crisis dyads](Output/prior_opponent_crisis_dyads.csv). In the same eleven agreements, ten name a third country recorded opposite the client in a different crisis in the preceding decade. The registers cover all 23 adversary restrictions in the 93-treaty sample and distinguish general clauses from those with a coded threat state. The [additional source notes](Data/other_adversary_clause_sources.csv) identify relevant clauses and discrepancies.
- [Prior militarized disputes](Output/prior_dispute_matches.csv). Dyadic MID 4.03 yields a match in eleven of eleven agreements in the trigger group and five of eight agreements with an ATOP-coded state in the comparison group. Requiring use of force or war gives nine of eleven and five of eight. Blank match fields mean no named third state in the ATOP fields. A zero records no match in the dataset. A positive match gives no information about who initiated the dispute.
- [Pre-existing shared opponents](Output/shared_opponent_sensitivity.csv). The Firth sensitivity model uses a third state faced by both signatories in the five years before the ten-year trigger window opens. All 93 observations are retained. See the [variable and coverage definitions](Data/data_dictionary.md) and [treaty histories](Data/shared_opponent_history.csv).

```sh
Rscript Analysis/check_named_opponents.R \
  '/path/to/ATOP 5.1 (.csv)/atop5_1aph.csv' \
  '/path/to/icbdy_v16.csv'
```

To reproduce the broader comparisons in Table 6 and the shared-opponent sensitivity fit:

```sh
python3 Analysis/audit_prior_opponents.py '/path/to/ATOP 5.1 (.csv)' '/path/to/ICB-v16-directory'
python3 Analysis/check_prior_disputes.py '/path/to/atop5_1aph.csv' '/path/to/dyadic_mid_4.03.csv'
Rscript Analysis/check_prior_shared_opponents.R
```

Download the [Dyadic MIDs 4.03 distribution](https://correlatesofwar.org/wp-content/uploads/dyadic_mid_4.03_update.zip) from the [Correlates of War project](https://correlatesofwar.org/data-sets/mids/). The SHA-256 of the uncompressed CSV is `9d26eedd792a0067f590f038c3b7b240bd373cd70200ee729241e1078c6957c3`. Use the directed client-first record for any year in the lookback, keeping both sides' historical state codes. The audit preserves the state, dispute ID and observed years for each match.

A separate [candidate list](Output/intervention_candidates.csv) uses ICB v15 and project-specific intervener classifications to locate historical episodes for source tracing. Regenerating this list requires the original supplementary role file, which is separate from official ICB. The input directory must have this structure:

```text
Data_ICB/
  Data_ICB_V15/ICB1 v15 data.csv
  Data_ICB_V15/ICB2 v15 data.csv
  Data_Intervener/icb_interveners_prompt_run_20241122 copy 2.csv
```

```sh
Rscript Analysis/trace_intervention_candidates.R '/path/to/Data_ICB'
```

This optional script retains role codes 2–5, requires the crisis to begin in the ten-year window and end before the signature year, and excludes a patron listed as a primary crisis actor. Source labels lack the direction and exact date of intervention. The candidate list is used for tracing and does not enter the regressions.

## Rebuild the editable manuscript

The figures are generated by the R scripts above. The text, tables and bibliography are in `Manuscript/article.md`. The command below uses Python 3 with `python-docx` installed and regenerates `Manuscript/article.docx` from that source and the figures. The tables in the manuscript are a snapshot of the reported estimates. After changing the analysis, update the numbers in the text and tables before rebuilding. The DOCX can be exported to PDF in Word or LibreOffice.

```sh
python3 Analysis/render_manuscript.py
```

## Files

| Location | Contents |
|---|---|
| `Manuscript/` | Editable Word document, PDF and Markdown source. |
| `Data/` | Treaty-level file, codebook, sample counts and raw-source checksums. |
| `Analysis/build_data.R`, `Analysis/run_models.R`, `Analysis/firth.R` | Raw-file reconstruction, analysis driver and penalized-likelihood estimator. |
| `Analysis/draw_figures.R` | Publication figures based on the regression results and observed counts. |
| `Analysis/check_named_opponents.R`, `Analysis/trace_intervention_candidates.R` | Source verification and case selection. |
| `Output/models.csv`, `focal_estimates.csv`, `counts.csv` | Coefficients, intervals, p-values and descriptive counts. For linear models, estimates are in percentage points. |
| `Output/within_patron.csv`, `paired_outcomes.csv`, `design_audit.csv`, `design_overlap.csv` | Within-patron comparisons, direct tests of differences between outcomes, and pre-exposure overlap checks. |
| `Output/treaty_audit.csv`, `threat_target_audit.csv`, `intervention_candidates.csv` | Historical evidence registers and intervention leads. |
| `Output/figure_1_estimates.png`, `figure_2_conditions.png`, `R_session.txt` | Rendered figures and R environment details. |

## Optional democracy adjustment

A separate check evaluates the possibility that democratic partners write different defense commitments. The included [treaty-level regime scores](Data/polity_lags.csv) come from the Center for Systemic Peace's [Polity5 annual file](https://systemicpeace.org/inscrdata.html). Both members must have an observed revised score (POLITY2) in the calendar year before signature. Joint democracy is 1 when both score at least +6. A missing country-year or score remains missing. State codes are matched by year; the Austrian Empire before 1867 is COW 300 and Polity 305. The [Polity5 manual](https://www.systemicpeace.org/inscr/p5manualv2018.pdf) explains how the revised series treats interruptions and transitions.

```sh
Rscript Analysis/check_democracy.R
```

To reconstruct the optional input directly from the original Excel workbook, use Python 3 with `xlrd` installed and then rerun the R command above.

```sh
python3 Analysis/build_polity.py '/path/to/p5v2018.xls'
```

The original workbook's MD5 is `036d1a3232478536fd763c9f329ee22a`. The [matched-sample results](Output/democracy_sensitivity.csv) compare each main specification with and without joint democracy on identical records. Eighty treaties have scores for both states; 67 also have a complete ICB calendar window. In that ICB sample, the trigger–conditions odds ratio changes from 10.39 to 9.22 (95% interval 2.55–38.76). Only three of the 67 treaties join two democracies. The score precedes the new treaty, but may postdate earlier cooperation.
