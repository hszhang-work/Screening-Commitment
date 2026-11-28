# Run at the project root. Pass the directory containing each raw file set:
# Rscript Analysis/build_data.R ATOP_CSV_DIR NMC_CSV BENSON_DTA ICB1_V16_CSV
args <- commandArgs(trailingOnly = TRUE)
wide <- length(args) == 5L && args[5] == "--expanded"
if (length(args) != 4L && !wide) {
  stop("Expected ATOP_CSV_DIR NMC_CSV BENSON_DTA ICB1_V16_CSV and optionally --expanded")
}
source_files <- c(phase = file.path(args[1], "atop5_1aph.csv"),
                  member = file.path(args[1], "atop5_1m.csv"),
                  nmc = args[2], benson = args[3], icb1 = args[4])
stopifnot(all(file.exists(source_files)))
phase <- read.csv(source_files["phase"])
member <- read.csv(source_files["member"])
nmc <- read.csv(source_files["nmc"])
benson <- foreign::read.dta(source_files["benson"])
icb <- read.csv(source_files["icb1"], check.names = FALSE)
icb <- icb[!is.na(icb$crisno), ]
stopifnot(nrow(icb) == 512, !anyDuplicated(icb$crisno), identical(icb$crisno[is.na(icb$yrtrig)], 510L))

key <- function(...) paste(..., sep = "/")
join_unique <- function(left, right) {
  stopifnot(!anyDuplicated(right))
  match(left, right)
}
phase_key <- function(id, year) key(sprintf("%.2f", id), year)
matched_rows <- join_unique(phase_key(benson$atopid, benson$startyear),
                            phase_key(phase$atopidphase, phase$begyr))
keep <- !is.na(matched_rows)
matched_n <- sum(keep)
stopifnot(!anyDuplicated(matched_rows[keep]))
source_row <- match(seq_len(nrow(phase)), matched_rows)
b <- benson[source_row, ]
deterrent <- with(b, uncond_det == 1 | cond_det == 1 | pure_cond_det == 1 | prob_det == 1)
in_benson <- !is.na(deterrent) & deterrent
public_first <- with(phase, bilat == 1 & phase %in% c(0,1) & pubsecr == 0)
select <- which(public_first & (wide | in_benson))
if (!wide) select <- matched_rows[matched_rows %in% select]
a <- phase[select, ]
b <- b[select, ]
in_benson <- in_benson[select]
public_bilat_n <- nrow(a)

get_cinc <- function(country, year) {
  pos <- join_unique(key(country, year), key(nmc$ccode, nmc$year))
  nmc$cinc[pos]
}
cap1 <- get_cinc(a$mem1, a$begyr - 1)
cap2 <- get_cinc(a$mem2, a$begyr - 1)
min_ratio <- if (wide) 1.5 else 2
eligible <- which(cap1 > 0 & cap2 > 0 & pmax(cap1, cap2) >= min_ratio * pmin(cap1, cap2))
d <- data.frame(atop_id = a$atopid, phase = a$phase, year = a$begyr,
                patron_cow = ifelse(cap1 > cap2, a$mem1, a$mem2),
                client_cow = ifelse(cap1 > cap2, a$mem2, a$mem1),
                ratio = pmax(cap1, cap2) / pmin(cap1, cap2),
                y2_discretion = ifelse(in_benson, b$discret_intervene, NA_integer_))[eligible, ]
if (wide) d$benson_deterrent <- as.integer(in_benson[eligible])
asymmetric_n <- nrow(d)
j <- join_unique(key(d$atop_id, d$phase, d$year, d$patron_cow),
                 key(member$atopid, member$phase, member$yrent, member$member))
stopifnot(!anyNA(j))
d$y1_conditions <- member$defcon[j]
d$cond_adversary <- member$defcoadv[j]
d$cond_geography <- member$defcoloc[j]
d$cond_unprovoked <- member$defconpr[j]
d <- d[member$defense[j] == 1, ]
d$log_ratio <- log(d$ratio)
d$post1945 <- as.integer(d$year > 1945)
d$trend_decades <- (d$year - 1900) / 10
d$dyad <- key(pmin(d$patron_cow,d$client_cow),pmax(d$patron_cow,d$client_cow))
old <- subset(phase, bilat == 1 & (defense == 1 | consul == 1))
old_pair <- key(pmin(old$mem1, old$mem2), pmax(old$mem1, old$mem2))

history_ids <- function(i, from, until) {
  hits <- old_pair == d$dyad[i] & old$atopid != d$atop_id[i] &
    old$begyr <= until & (old$endyr >= from | old$endyr == 0)
  sort(unique(old$atopid[which(hits)]))
}
histories <- lapply(seq_len(nrow(d)), function(i) history_ids(i, d$year[i]-10, d$year[i]-1))
d$x_prior <- as.integer(lengths(histories) > 0)
d$prior_atop_ids <- vapply(histories, paste, collapse = "|", FUN.VALUE = character(1))
d$prior_at_tminus11 <- vapply(seq_len(nrow(d)), function(i)
  as.integer(length(history_ids(i, d$year[i]-11, d$year[i]-11)) > 0), integer(1))
pre_p <- get_cinc(d$patron_cow, d$year-11)
pre_c <- get_cinc(d$client_cow, d$year-11)
d$log_ratio_tminus11 <- NA_real_
pre_ok <- which(pre_p > 0 & pre_c > 0)
d$log_ratio_tminus11[pre_ok] <- log(pre_p[pre_ok] / pre_c[pre_ok])
d$client_state_years10 <- vapply(seq_len(nrow(d)), function(i)
  sum((d$year[i] - (1:10)) %in% nmc$year[nmc$ccode == d$client_cow[i]]), integer(1))

# Exact country codes (including distinct postwar Korean states and Taiwan).
# Only a single named state can match. Codes 995--997 identify internal,
# nonstate or multiple actors; nonmatches indicate no single-state attribution.
# Blank crisis-history fields have missing coverage, not a zero value.
d$trigger10 <- d$direct_violence10 <- NA_integer_
d$trigger_crisno <- rep(NA_character_, nrow(d))
for (i in seq_len(nrow(d))) {
  t <- d$year[i]
  if (t - 10 < 1918 || t - 1 > 2021) next
  hits <- which(icb$trigent == d$client_cow[i] & icb$yrtrig >= t-10 & icb$yrtrig < t)
  d$trigger10[i] <- as.integer(length(hits) > 0)
  d$direct_violence10[i] <- as.integer(any(icb[["break"]][hits] == 9))
  d$trigger_crisno[i] <- paste(icb$crisno[hits], collapse = "|")
}
if (wide) {
  stopifnot(!anyDuplicated(d$atop_id), all(d$y1_conditions %in% 0:1))
  for (years in c(5L, 15L)) {
    d[[paste0("prior", years)]] <- vapply(seq_len(nrow(d)), function(i)
      as.integer(length(history_ids(i, d$year[i] - years, d$year[i] - 1)) > 0), integer(1))
    d[[paste0("trigger", years)]] <- vapply(seq_len(nrow(d)), function(i) {
      yr <- d$year[i]
      if (yr - years < 1918 || yr - 1 > 2021) return(NA_integer_)
      as.integer(any(icb$trigent == d$client_cow[i] & icb$yrtrig >= yr - years &
                       icb$yrtrig < yr, na.rm = TRUE))
    }, integer(1))
  }
  original <- read.csv("Data/treaties.csv")
  common <- subset(d, ratio >= 2 & benson_deterrent == 1)
  check <- c("y1_conditions","y2_discretion","x_prior","trigger10","patron_cow","client_cow")
  stopifnot(setequal(common$atop_id, original$atop_id),
            identical(unname(as.matrix(common[match(original$atop_id,common$atop_id), check])),
                      unname(as.matrix(original[check]))))
  write.csv(d, "Data/eligible_treaties.csv", row.names = FALSE, na = "NA")
  quit(status = 0)
}
stopifnot(nrow(d) == 108, !anyDuplicated(d$atop_id), sum(d$x_prior) == 28,
          sum(d$y1_conditions) == 41, sum(d$y2_discretion) == 13,
          sum(!is.na(d$trigger10)) == 93, sum(d$trigger10, na.rm = TRUE) == 21)
dir.create("Data", showWarnings = FALSE)
write.csv(d, "Data/treaties.csv", row.names = FALSE, na = "NA")
flow <- data.frame(stage = c("Benson agreement/phase rows", "Exact ATOP phase and start year",
  "Initial public bilateral deterrent agreement", "Positive prior-year CINC and >=2:1 ratio",
  "Stronger state owes defense", "Ten-year ICB calendar window", "Plus ten client NMC years"),
  n = c(nrow(benson), matched_n, public_bilat_n, asymmetric_n, nrow(d), sum(!is.na(d$trigger10)),
        sum(!is.na(d$trigger10) & d$client_state_years10 == 10)))
write.csv(flow, "Data/sample_flow.csv", row.names = FALSE)
write.csv(data.frame(file=basename(source_files), md5=unname(tools::md5sum(source_files))),
          "Data/source_checksums.csv", row.names = FALSE)
