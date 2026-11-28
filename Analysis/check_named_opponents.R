# Run from the project root:
# Rscript Analysis/check_named_opponents.R ATOP_PHASE_CSV ICB_DYAD_V16_CSV
# Checks the machine-matched fields against the manually annotated treaty register.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2L) stop("Expected ATOP_PHASE_CSV and ICB_DYAD_V16_CSV")
phase <- read.csv(args[1])
dyads <- read.csv(args[2])
treaties <- read.csv("Data/treaties.csv")
audit <- read.csv("Output/threat_target_audit.csv")
target <- subset(treaties, trigger10 == 1 & cond_adversary == 1)
stopifnot(!anyDuplicated(audit$atop_id), setequal(target$atop_id, audit$atop_id))
target <- target[match(audit$atop_id, target$atop_id), ]
keys <- function(data, id) paste(id, data$phase)
stopifnot(!anyDuplicated(keys(phase, phase$atopid)))
matched <- match(keys(target, target$atop_id), keys(phase, phase$atopid))
stopifnot(!anyNA(matched))
for (i in seq_len(nrow(target))) {
  d <- target[i, ]
  ids <- as.integer(strsplit(as.character(d$trigger_crisno), "|", fixed = TRUE)[[1]])
  earlier <- subset(dyads, crisno %in% ids & year < d$year)
  opponents <- sort(unique(c(earlier$statea[earlier$stateb == d$client_cow],
                             earlier$stateb[earlier$statea == d$client_cow])))
  named <- unlist(phase[matched[i], c("statthr1", "statthr2")], use.names = FALSE)
  named <- named[!is.na(named) & named > 0]
  stopifnot(length(opponents) > 0, length(named) > 0,
            paste(opponents, collapse = "|") == as.character(audit$opponent_codes[i]),
            paste(named, collapse = "|") == as.character(audit$atop_named_threat_codes[i]),
            any(opponents %in% named) == as.logical(audit$exact_state_match[i]))
}
cat("Verified", nrow(audit), "treaties;", sum(as.logical(audit$exact_state_match)),
    "exact matches between a prior crisis opponent and an explicitly named treaty threat.\n")
