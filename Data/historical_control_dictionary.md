# Additional controls and matched-sample regressions

`historical_controls.csv` has one row per treaty, joined by `atop_id`. Source-file hashes appear in `historical_control_sources.csv`. Missing numeric values are blank. The source selection follows the April thesis and its two empirical R Markdown files, *Revision 0323* and *Revising-Explaining Ambiguity in Alliance- A Patron-Client Screening Perspective copy*. The revisions align changing covariates with the calendar year before a treaty was signed. This year falls inside the ten-year exposure window, so any association adjusted for such a covariate remains observational.

| Field | Construction and interpretation |
|---|---|
| `lag_year` | Calendar year before signing. |
| `nearby` | 1 if the two members' homelands shared a land border or lay across no more than 24 miles of open water in that year (COW 3.2 types 1–3), otherwise 0. Geographic proximity can shape opportunities for cooperation, the cost of assistance and shared threats. |
| `client_other_neighbors`, `log_other_neighbors` | Distinct other states contiguous to the client under the same rule, excluding its prospective patron. The regression takes the natural logarithm of one plus the count. A system member with no such neighbor receives zero. The count describes regional geography. It does not identify states willing to offer alternative protection. |
| `patron_spending_share`, `patron_log_spending_share` | Positive patron military expenditure divided by all nonnegative military expenditures reported in the same year in NMC 6.0, and its natural logarithm. A nonpositive or missing numerator receives a missing value. The numerator is in thousands of current pounds before 1914 and thousands of current US dollars thereafter. Normalizing within year cancels the shared currency units. Changes in reporting coverage and real domestic purchasing power remain. The ratio captures a patron’s material scale alongside the main dyadic CINC ratio. Military expenditure is itself a component of CINC. |
| `patron_cepii_iso`, `client_cepii_iso` | Source labels for a conservative postwar comparison. The crosswalk in the construction script selects source entities. It excludes entities without corresponding reference geography such as the USSR, federal Yugoslavia and divided Germany. A source endpoint can be known even if its counterpart has no corresponding entry. |
| `distw_km`, `log_distw` | CEPII GeoDist's population-weighted bilateral city distance in kilometers and its natural logarithm. CEPII is static. The postwar subset excludes known state-identity mismatches, including Pakistan before separation from Bangladesh. Other territorial and population changes can still affect comparability. This variable supplies a check on 46 treaties, all signed after 1945. |

The main historical geography measures retain all 108 treaties, including 40 neighboring pairs. The neighbor count ranges from zero to eight. Lagged joint democracy comes separately from `polity_lags.csv`. The main criterion is a POLITY2 score of at least 6 in both states. The April coding uses greater than 6 in both. Both thresholds are reported. The core models retain their original sample definitions.

## Run the analysis

Run the following from the project root to estimate the two outcomes separately. Within each control block, the baseline and expanded specifications use exactly the same treaties. All rows report Firth odds ratios with 95% penalized profile-likelihood intervals and two-sided penalized likelihood-ratio p-values.

```sh
Rscript Analysis/control_ladder.R
```

`Output/control_ladder.csv` contains every non-intercept coefficient and the model formula. `Output/control_coverage.csv` counts the observations, outcome events, informative exposure combinations and signatories for each block. In the spending block that omits the United States, only four historical treaties retain a discretion event. The regime, spending and distance blocks represent separate comparisons. Adding all predictors together would condition on different sources of missingness while leaving few discretion events.

The raw rebuild requires Python 3 with xlrd. Use the releases named below, substituting the installed file paths.

```sh
python3 Analysis/build_historical_controls.py contdird.csv NMC-60-abridged.csv dist_cepii.xls
Rscript Analysis/control_ladder.R
```

Data providers supply [COW Direct Contiguity 3.2](https://correlatesofwar.org/data-sets/direct-contiguity/), [COW National Material Capabilities 6.0](https://correlatesofwar.org/data-sets/national-material-capabilities/) and [CEPII GeoDist](https://web.cepii.fr/CEPII/en/bdd_modele/bdd_modele_item.asp?id=6).
