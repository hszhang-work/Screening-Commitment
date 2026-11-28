# Run from the repository root. With no arguments, re-fit the paired models.
# To rebuild the treaty register first, pass ICB_DYAD_V16_CSV NMC_60_CSV.
# Both specifications use the entire ten-year ICB sample and the same outcome.
source("Analysis/firth.R")
args <- commandArgs(trailingOnly = TRUE)
if (!length(args) %in% c(0L, 2L)) stop("Expected no arguments, or ICB_DYAD_V16_CSV NMC_60_CSV")
treaties <- subset(read.csv("Data/treaties.csv"), !is.na(trigger10))
history_path <- "Data/shared_opponent_history.csv"
status_levels <- c("no_match_full_history", "shared_opponent", "no_match_incomplete_history")

if (length(args)) {
  dyads <- read.csv(args[1])
  nmc <- read.csv(args[2], colClasses = c(ccode = "integer", year = "integer"))
  state_years <- paste(nmc$ccode, nmc$year)
  membership <- function(code, year) paste(code, year) %in% state_years
  # Use the dyad's observed calendar year even for an ongoing crisis. Do not
  # attach all eventual opponents from later years of the same system crisis.
  valid <- membership(dyads$statea, dyads$year) & membership(dyads$stateb, dyads$year)
  dyads <- dyads[valid, ]
  oriented <- rbind(
    data.frame(state = dyads$statea, other = dyads$stateb, dyads[c("year", "crisno")]),
    data.frame(state = dyads$stateb, other = dyads$statea, dyads[c("year", "crisno")])
  )
  # Each pair of numeric codes uses the main analysis's exact state identities.
  # In the trace, keep the first qualifying dyad year per opponent and crisis.
  trace_events <- function(rows, shared) {
    keep <- rows[rows$other %in% shared, ]
    keep <- keep[order(keep$other, keep$crisno, keep$year), ]
    keep <- keep[!duplicated(keep[c("other", "crisno")]), ]
    if (!nrow(keep)) return("")
    paste(paste(keep$other, keep$crisno, keep$year, sep = "/"), collapse = "|")
  }
  build_history <- function(i) {
    treaty <- treaties[i, ]
    years <- seq(treaty$year - 15L, treaty$year - 11L)
    stopifnot(min(years) >= 1918, max(years) <= 2021)
    both_years <- sum(membership(treaty$patron_cow, years) & membership(treaty$client_cow, years))
    recent <- oriented[oriented$year %in% years &
                       !oriented$other %in% c(treaty$client_cow, treaty$patron_cow), ]
    patron <- recent[recent$state == treaty$patron_cow, ]
    client <- recent[recent$state == treaty$client_cow, ]
    shared <- sort(intersect(patron$other, client$other))
    status <- if (length(shared)) "shared_opponent" else if (both_years == length(years))
      "no_match_full_history" else "no_match_incomplete_history"
    data.frame(atop_id = treaty$atop_id, window_start = min(years), window_end = max(years),
               joint_state_years = both_years, history_status = status,
               shared_state_codes = paste(shared, collapse = "|"),
               patron_trace = trace_events(patron, shared), client_trace = trace_events(client, shared))
  }
  history <- do.call(rbind, lapply(seq_len(nrow(treaties)), build_history))
  write.csv(history, history_path, row.names = FALSE)
}

history <- read.csv(history_path, colClasses = c(shared_state_codes = "character"))
stopifnot(!anyDuplicated(history$atop_id), !anyDuplicated(treaties$atop_id),
          setequal(history$atop_id, treaties$atop_id), nrow(treaties) == 93L)
history <- history[match(treaties$atop_id, history$atop_id), ]
stopifnot(all(history$window_start == treaties$year - 15L),
          all(history$window_end == treaties$year - 11L),
          all(history$joint_state_years %in% 0:5),
          all(history$history_status %in% status_levels))
treaties$history_status <- factor(history$history_status, levels = status_levels)
reference <- c("x_prior", "trigger10", "log_ratio", "post1945")
fit <- function(terms, label) {
  x <- model.matrix(reformulate(terms), treaties)
  stopifnot(nrow(x) == nrow(treaties))
  focal <- c("trigger10", grep("^history_status", colnames(x), value = TRUE))
  result <- firth_logit(x, treaties$y1_conditions, focal)
  data.frame(model = label, outcome = "y1_conditions", n = nrow(x),
             events = sum(treaties$y1_conditions), result, row.names = NULL)
}
models <- rbind(fit(reference, "reference"),
                fit(c(reference, "history_status"), "earlier_shared_opponent"))
write.csv(models, "Output/shared_opponent_sensitivity.csv", row.names = FALSE)
print(with(treaties, table(history_status, trigger10)))
print(with(treaties, table(history_status, trigger10, y1_conditions)))
print(models, digits = 4, row.names = FALSE)
