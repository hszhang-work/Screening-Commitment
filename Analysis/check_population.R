# Compare treaty populations and presignature observation windows.
# The scope-only population is defined independently of the Benson match.
source("Analysis/firth.R")
treaties <- read.csv("Data/eligible_treaties.csv", na.strings = "NA")
treaties$prior10 <- treaties$x_prior
fit_comparison <- function(d, population, threshold, years, outcome, exposure) {
  x <- paste0("prior", years)
  z <- paste0("trigger", years)
  focal <- if (exposure == "cooperation") x else z
  predictors <- c(x, if (exposure == "trigger") z, "log_ratio", "post1945")
  keep <- complete.cases(d[c(predictors, outcome)])
  d <- d[keep, ]
  f <- firth_logit(model.matrix(reformulate(predictors), d), d[[outcome]], focal)
  exposed <- d[[focal]] == 1
  data.frame(population, threshold, years, outcome, exposure, n = nrow(d),
             events = sum(d[[outcome]]), exposed = sum(exposed),
             exposed_events = sum(d[[outcome]][exposed]), first = min(d$year),
             last = max(d$year), f[c("estimate","lo","hi","p")])
}
out <- list()
for (threshold in c(1.5, 2, 3, 5)) {
  eligible <- subset(treaties, ratio >= threshold)
  matched <- subset(eligible, benson_deterrent == 1)
  out[[length(out) + 1]] <- fit_comparison(matched, "matched", threshold, 10, "y2_discretion", "cooperation")
  out[[length(out) + 1]] <- fit_comparison(matched, "matched", threshold, 10, "y1_conditions", "trigger")
  out[[length(out) + 1]] <- fit_comparison(eligible, "ATOP_scope", threshold, 10, "y1_conditions", "trigger")
}
fixed <- subset(treaties, ratio >= 2 & benson_deterrent == 1)
for (years in c(5, 10, 15)) {
  out[[length(out) + 1]] <- fit_comparison(fixed, "common_years", 2, years, "y2_discretion", "cooperation")
  out[[length(out) + 1]] <- fit_comparison(subset(fixed, !is.na(trigger15)), "common_years", 2,
                                            years, "y1_conditions", "trigger")
}
write.csv(do.call(rbind,out), "Output/population_sensitivity.csv", row.names = FALSE)
