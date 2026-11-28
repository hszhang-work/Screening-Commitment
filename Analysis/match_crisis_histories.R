# Run from the repository root with Rscript Analysis/match_crisis_histories.R.
# Outcome-blind historical comparisons, with no replacement. These are feasibility
# and assignment-sensitivity checks among signed agreements, not a randomization.
d <- read.csv("Data/treaties.csv", na.strings = "NA")
eligible <- subset(d, !is.na(trigger10) & is.finite(log_ratio_tminus11))
era <- function(year) cut(year, c(-Inf,1945,1949,1989,Inf), right = TRUE,
                          labels = c("through 1945","1946-49","1950-89","1990 onward"))
eligible$period <- era(eligible$year)
design_columns <- c("atop_id","patron_cow","client_cow","year","period",
                    "prior_at_tminus11","log_ratio_tminus11","trigger10","client_state_years10")
make_pairs <- function(design) {
  treated <- subset(design, trigger10 == 1)
  control <- subset(design, trigger10 == 0)
  pool <- merge(treated, control, by = c("patron_cow","period","prior_at_tminus11"),
                suffixes = c("_trigger","_none"))
  pool$year_gap <- abs(pool$year_trigger - pool$year_none)
  pool$power_gap <- abs(pool$log_ratio_tminus11_trigger - pool$log_ratio_tminus11_none)
  pool <- subset(pool, year_gap <= 10 & power_gap <= log(4))
  pool$distance <- pool$year_gap / 10 + pool$power_gap / log(4)
  pool <- pool[order(pool$atop_id_trigger,pool$atop_id_none), ]
  # Each patron defines a small independent matching subproblem. Enumerate all
  # allowable assignments and maximize the number of pairs, then minimize the
  # sum of distances scaled by the two calipers. ATOP IDs break exact ties.
  select_pairs <- function(g) {
    ids <- unique(g$atop_id_trigger)
    best <- integer()
    best_cost <- Inf
    search <- function(i, picked, used, cost) {
      if (i > length(ids)) {
        if (length(picked) > length(best) ||
            (length(picked) == length(best) && cost < best_cost)) {
          best <<- picked
          best_cost <<- cost
        }
        return(invisible(NULL))
      }
      choices <- which(g$atop_id_trigger == ids[i] & !g$atop_id_none %in% used)
      for (j in choices) {
        search(i + 1L, c(picked,j), c(used,g$atop_id_none[j]), cost + g$distance[j])
      }
      search(i + 1L, picked, used, cost)
    }
    search(1L, integer(), integer(), 0)
    g[best, , drop = FALSE]
  }
  chosen <- do.call(rbind, lapply(split(pool,pool$patron_cow), select_pairs))
  stopifnot(!anyDuplicated(chosen$atop_id_trigger), !anyDuplicated(chosen$atop_id_none))
  list(pairs = chosen, possible = length(unique(pool$atop_id_trigger)))
}
designs <- list(pre_window = eligible, full_state_history = subset(eligible, client_state_years10 == 10))
pair_files <- test_files <- flow_files <- balance_files <- list()
for (name in names(designs)) {
  data <- designs[[name]]
  selected <- make_pairs(data[design_columns])
  pairs <- selected$pairs
  t <- d[match(pairs$atop_id_trigger,d$atop_id),]
  c0 <- d[match(pairs$atop_id_none,d$atop_id),]
  pair_files[[name]] <- data.frame(design = name, pairs, trigger_crises = t$trigger_crisno,
                                  scope_trigger = t$y1_conditions, scope_none = c0$y1_conditions,
                                  discretion_trigger = t$y2_discretion, discretion_none = c0$y2_discretion)
  flow_files[[name]] <- data.frame(design = name, pool = nrow(data), exposed_pool = sum(data$trigger10),
                                exposed_with_eligible_control = selected$possible, pairs = nrow(pairs),
                                patrons = length(unique(pairs$patron_cow)))
  variables <- c("year","log_ratio_tminus11","prior_at_tminus11","client_state_years10")
  for (v in variables) {
    a <- data[data$trigger10==1,v]
    b <- data[data$trigger10==0,v]
    pooled_sd <- sqrt((var(a)+var(b))/2)
    before <- mean(a)-mean(b)
    after <- mean(t[[v]])-mean(c0[[v]])
    balance_files[[length(balance_files)+1L]] <- data.frame(
      design=name,variable=v,prior_mean_difference=before,matched_mean_difference=after,
      prior_standardized_difference=before/pooled_sd, matched_standardized_difference=after/pooled_sd)
  }
  for (y in c("y1_conditions","y2_discretion")) {
    diff <- t[[y]] - c0[[y]]
    discordant <- sum(diff != 0)
    pos <- sum(diff == 1)
    # Under a sharp null, condition on discordant pairs. Gamma bounds the
    # within-pair assignment odds ratio. The upper one-sided P bound is for
    # MORE events after a client trigger. Cases reused across historical crises
    # can invalidate independent-pair inference; the values are diagnostics.
    for (g in c(1, 1.25, 1.5, 2, 3)) {
      p <- g/(g+1)
      p_upper <- if (!discordant) 1 else pbinom(pos-1, discordant, p, lower.tail = FALSE)
      p_two <- if (!discordant) 1 else binom.test(pos,discordant,p=.5)$p.value
      test_files[[length(test_files)+1L]] <- data.frame(
        design=name,outcome=y,n_pairs=nrow(pairs),event_trigger=sum(t[[y]]),
        event_none=sum(c0[[y]]),positive_pairs=pos,negative_pairs=discordant-pos,
        discordant_pairs=discordant,paired_difference_pp=100*mean(diff),
        gamma=g,p_upper_one_sided=p_upper,p_exact_two_sided_at_gamma1=p_two)
    }
  }
}
dir.create("Output",showWarnings=FALSE)
write.csv(do.call(rbind,flow_files), "Output/crisis_match_flow.csv",row.names=FALSE)
write.csv(do.call(rbind,pair_files), "Output/crisis_matched_pairs.csv",row.names=FALSE)
write.csv(do.call(rbind,test_files), "Output/crisis_matched_tests.csv",row.names=FALSE)
balances <- do.call(rbind,balance_files)
balances[] <- lapply(balances, function(v) {if (is.numeric(v)) v[!is.finite(v)] <- NA_real_; v})
write.csv(balances, "Output/crisis_match_balance.csv",row.names=FALSE,na="")
