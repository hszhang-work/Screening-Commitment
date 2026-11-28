# Matched treaties and dependence on historical episodes

## What the comparison asks

Among signed treaties for which a comparable agreement can be found, how much more often does a defense provision appear when the client had triggered a crisis in the preceding decade? The exposed and comparison treaties receive equal weight within each pair. This target concerns jointly selected signatories. It excludes clients that never obtained a treaty. A trigger can be a demand, an escalation or another event. These different exposures, selection into signing, shared crises, and residual differences in pre-existing interests limit a causal interpretation.

Run both commands from the project root.

```sh
Rscript Analysis/match_crisis_histories.R
Rscript Analysis/check_history_influence.R
```

## Matching without inspecting either provision

Among the 93 treaties with ten years of ICB calendar coverage, 76 have the capabilities of both parties measured at t−11, before the exposure window opens. Eighteen of these 76 have a client trigger. Each exposed treaty can be compared with an unexposed treaty only when the two have the same patron, the same broad historical period and the same status of a bilateral defense or consultation tie at t−11. Signature years can differ by at most ten and the two baseline capability ratios by at most a factor of four. Periods are through 1945, 1946–49, 1950–89, and 1990 onward. The short postwar interval separates the European treaty settlement already identified in the historical review. The period and signature timing describe the context of treaty selection. They do not precede the history window.

Within each patron the algorithm enumerates eligible pairs, maximizes the number of distinct matched treaties, and minimizes the total absolute calendar and baseline log-ratio gap scaled by the two calipers. An individual treaty is used at most once. Ties in the objective are resolved by the numeric ATOP IDs. Both outcomes stay out of the matching inputs. The resulting cases can still share a patron, client or trigger.

Eight exposed treaties have an eligible comparison, and seven can be matched without reuse. The 14 treaties represent six patrons. Across the seven pairs the mean year difference is 1.29 years (standardized difference 0.09, versus −0.57 before matching). The mean difference in pre-window log relative power is −0.64 (standardized difference −0.47, versus −0.76 before matching). The denominator for each standardized difference is the pooled pre-match standard deviation. The remaining power imbalance, limited overlap, and lack of detailed measures of common threats all matter.

Four exposed and three unexposed treaties limit defense, while one exposed and two unexposed treaties carry the discretion code. Only one pair differs on each provision. The pairs that differ are not the same pair. For scope the difference is 14.3 percentage points. For discretion it is −14.3 points. The exact two-sided McNemar p-value is 1 for each outcome. Restricting further to ten observed client capability years gives six pairs and the same discordance counts.

The sensitivity calculation applies Rosenbaum's matched-pair bounds to the directional hypothesis of *more* provisions after a trigger. Under a sharp null and independent assignments across pairs, a hidden factor may make the odds of having a trigger history differ by up to Γ within a pair. Conditional on the discordant pairs, the upper one-sided tail is binomial with success probability Γ/(1+Γ). For scope its upper p-value is 0.50 at Γ=1 and 0.667 at Γ=2. Even the idealized equal-odds comparison is uninformative here. Three of the matched exposed treaties draw on the same Hungarian crisis (ICB 113). The pairs therefore cannot be interpreted as seven independent natural experiments. [Rosenbaum 1987](https://doi.org/10.1093/biomet/74.1.13)

[Matched treaty IDs and covariates](../Output/crisis_matched_pairs.csv) · [Sample flow](../Output/crisis_match_flow.csv) · [Covariate balance](../Output/crisis_match_balance.csv) · [Paired estimates and sensitivity bounds](../Output/crisis_matched_tests.csv)

## Influence of a patron or a crisis

The deletion analysis refits the original Firth regression and profiles its focal coefficient each time. It removes every treaty written by a particular patron in the estimation sample. For the ICB models it also deletes all treaties linked to a given triggering crisis, including treaties linked to that crisis as well as another one. An unexposed treaty is never reclassified as a result of deleting an episode. The group-deletion exercise asks how much an estimate depends on the treaties linked to an episode, rather than recalculating which states would have had an observed crisis in an alternative history.

Leaving out each of 31 patrons yields cooperation–discretion odds ratios from 0.27 to 0.42, with broad intervals spanning one throughout. Leaving out one of 28 patrons at a time produces trigger–scope odds ratios of 7.95–13.33. Leaving out the treaties linked to each of 21 separate crisis IDs gives 6.83–12.55. Deleting all 16 European dyads signed in 1945–49 gives 4.75 (95% profile interval 0.97–24.62). This last deletion includes both exposed and unexposed agreements. Individual deletions share most observations and many historical causes. The full-period deletion is a different and more demanding historical comparison. [All estimates and deletion IDs](../Output/history_influence.csv)
