# Optional source audit. Usage from project root:
# Rscript Analysis/trace_intervention_candidates.R path/to/Data_ICB
# Uses v15 for all three inputs, matching the original third-party role file.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop("Provide the Data_ICB directory. See README.md.")
raw <- args[1]
sample <- read.csv("Data/treaties.csv")
sys <- read.csv(file.path(raw, "Data_ICB_V15", "ICB1 v15 data.csv"))
actors <- read.csv(file.path(raw, "Data_ICB_V15", "ICB2 v15 data.csv"))
labels <- read.csv(file.path(raw, "Data_Intervener", "icb_interveners_prompt_run_20241122 copy 2.csv"))
roles <- subset(labels, intervener_category_id %in% 2:5)
events <- unique(merge(sys[c("crisno","crisname","yrtrig","yrterm")],
                       actors[c("crisno","cracid")], by = "crisno"))
names(events)[names(events) == "cracid"] <- "client_cow"
names(roles)[names(roles) == "cracid"] <- "patron_cow"
candidates <- merge(events, roles[c("crisno","patron_cow","intervener_category_id","intervener_category")],
                    by = "crisno")
candidates <- merge(sample[c("atop_id","year","patron_cow","client_cow")], candidates,
                    by = c("patron_cow","client_cow"))
candidates <- subset(candidates, year >= 1928 & yrtrig >= year - 10 & yrterm < year)
key <- function(crisis, country) paste(crisis,country,sep = "/")
listed_actor <- key(candidates$crisno,candidates$patron_cow) %in% key(actors$crisno,actors$cracid)
candidates <- unique(candidates[!listed_actor, ])
candidates <- candidates[order(candidates$year,candidates$atop_id,candidates$yrtrig), ]
write.csv(candidates, "Output/intervention_candidates.csv", row.names = FALSE, na = "")
