# Bayesian models of treaty provisions

Run these commands from the project root after the standard models. The first uses base R and the system’s C++17 compiler. The independent check uses base R. Both use the treaty-level data distributed in this repository.

```sh
Rscript Analysis/run_hierarchical.R
Rscript Analysis/verify_hierarchical.R
```

## Estimand and specification

Each Bernoulli regression has a common set of slopes and a normally distributed intercept for the stronger signatory. Repeated agreements by a patron inform its baseline probability of using a provision. Patrons with fewer treaties contribute less information about their own intercept and receive more shrinkage toward the group mean. This is an exchangeability assumption. A patron-level intercept correlated with a predictor can still bias the estimated slope. The models do not condition away all stable differences between patrons. They do not model correlation through a shared client, drafting conferences or treaty families.

The full sample uses previous bilateral cooperation, the log power ratio and the post-1945 indicator. The ICB sample adds the named client trigger to the same specification. Both outcomes are analyzed one at a time. A regional sensitivity analysis refits the ICB models after dropping treaties between two European states in 1945–49. All slopes except the power slope represent the complete zero-to-one contrast. Predictors are centered and the log power ratio is divided by its sample standard deviation. The intercept prior is Normal(0, 2). Binary contrasts and the one-standard-deviation power contrast have independent Normal(0, 1.5) priors, implying prior 95% odds ratios of roughly 0.05–19. For sensitivity the common slope standard deviation takes values 0.75 and 2.5. The patron standard deviation has a half-normal prior with scale 1. One check changes this scale to 2 while retaining the reference slopes. These choices regularize estimates in sparse cells and are wide enough to admit substantial positive or negative relationships. The wider prior is capable of admitting very large contrasts. All conclusions are conditional on the stated models.

The odds ratios are conditional on the patron intercept. For a probability-scale comparison, in every joint posterior draw the focal binary exposure is set to one for all observations and then to zero for all observations. Each treaty retains its observed covariates and that draw's intercept for its observed patron. After averaging over treaties, the two predicted probabilities are subtracted within the draw. The resulting median difference and equal-tail 95% credible interval describe the observed mix of signatory states. A different patron population can have different average probabilities. Posterior sign probabilities describe uncertainty given the model and prior. Neither the probability contrast nor the sign probability identifies a causal effect in these data.

## Estimation and verification

The sampler uses a noncentered group parameterization and an unconstrained log standard deviation with the transformation Jacobian. Four seeded, independently initialized Hamiltonian Monte Carlo chains run with 750 warmup iterations and 2,500 retained draws each. The analytic gradient is checked against central finite differences at each chain’s initial state. Momentum is fully refreshed on each iteration. The integrator uses unit mass, leapfrog integration, jittered step sizes and randomized trajectory lengths. The step-size adaptation stops at the end of warmup. A Metropolis acceptance decision corrects integration error.

The diagnostic file includes rank-normalized split and folded R-hat, bulk effective sample size and the smaller effective sample size of the 5% and 95% tail indicators. Values are calculated for the fixed coefficients, patron standard deviation, patron intercept deviations and standardized probabilities. Effective sizes use the initial monotone positive sequence and are conservatively capped at the raw draw count. The chains file records acceptance and counts of nonfinite proposals or absolute Hamiltonian error over 100 after warmup. Replicated data are drawn conditionally on the fitted intercepts for the same patrons and designs. Reported predictive checks compare overall positive outcomes, positives in the focal exposed group and the number of patrons with no positive outcomes. These are within-sample model checks, not a test on future treaties. [Vehtari et al. 2021](https://doi.org/10.1214/20-BA1221)

The four reference fits on the original samples are independently checked by integrating the patron effects via 72-node Gaussian quadrature. For each fit a multivariate Student-t proposal supplies 10,000 importance draws over slopes, intercept and log patron scale. The validation output records the largest normalized weight, importance-sampling effective size and difference between the two methods' posterior log-odds medians in posterior standard deviation units. This calculation does not reuse any of the HMC draws, gradients or posterior covariance estimates.

## Output

- `Output/hierarchical_effects.csv` contains posterior odds ratios, 95% intervals, posterior probabilities of positive slopes and profile-likelihood Firth estimates for the same sample.
- `Output/hierarchical_standardized.csv` contains risks, risk differences (proportions) and the log-odds standard deviation of the patron intercept.
- `Output/hierarchical_diagnostics.csv` and `Output/hierarchical_chains.csv` contain convergence and sampler diagnostics.
- `Output/hierarchical_ppc.csv` contains observed counts, posterior predictive intervals and upper-tail probabilities.
- `Output/hierarchical_validation.csv` compares posterior medians from the two numerical methods.
