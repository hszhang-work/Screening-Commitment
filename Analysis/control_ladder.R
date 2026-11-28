# Refit both outcomes on identical treaties within each comparison block.
# Input files ship with the repository. Run from its root.
source("Analysis/firth.R")
d <- Reduce(function(a,b) merge(a,b,by="atop_id"),
            lapply(c("treaties","historical_controls","polity_lags"),
                   function(file) read.csv(file.path("Data",paste0(file,".csv")))))
stopifnot(nrow(d)==108L, !anyDuplicated(d$atop_id))
d$joint_draft_threshold <- as.integer(d$patron_polity2 > 6 & d$client_polity2 > 6)
d$joint_draft_threshold[is.na(d$joint_democracy)] <- NA_integer_

# Each add-on addresses a separate rival. Avoid stacking all thin subsets.
# The material-power block compares the same jointly adjusted geographic
# baseline with and without the patron's share of reported world spending.
blocks <- list(
  geography=list(start=character(), add=c("nearby","log_other_neighbors")),
  budget=list(start=c("nearby","log_other_neighbors"),add="patron_log_spending_share"),
  budget_omit_US=list(start=c("nearby","log_other_neighbors"),add="patron_log_spending_share"),
  regime=list(start=c("nearby","log_other_neighbors"),add="joint_democracy"),
  original_regime_threshold=list(start=c("nearby","log_other_neighbors"),add="joint_draft_threshold"),
  distance=list(start=character(),add="log_distw")
)
out <- list()
flow <- list()
for (sample in c("historical","icb")) {
  base <- c("x_prior", if(sample=="icb") "trigger10", "log_ratio","post1945")
  for (block in names(blocks)) {
    cov <- blocks[[block]]
    use <- unique(c(base,cov$start,cov$add))
    z <- d[complete.cases(d[use]),]
    if(block == "budget_omit_US") z <- subset(z, patron_cow != 2L)
    # The CEPII comparison includes postwar treaties only.
    varying <- names(Filter(function(v) length(unique(v)) > 1L, z[use]))
    for (variant in c("same_rows_base","expanded")) {
      terms <- intersect(c(base,cov$start,if(variant=="expanded")cov$add),varying)
      x <- model.matrix(reformulate(terms),z)
      for (outcome in c("y1_conditions","y2_discretion")) {
        fit <- firth_logit(x,z[[outcome]],terms)
        out[[length(out)+1L]] <- data.frame(
          sample,block,variant,outcome,n=nrow(z),events=sum(z[[outcome]]),fit,
          formula=paste(terms,collapse=" + "))
      }
    }
    flow[[length(flow)+1L]] <- data.frame(sample, block, n=nrow(z),
      event_scope=sum(z$y1_conditions), event_discretion=sum(z$y2_discretion),
      prior_ties=sum(z$x_prior), prior_discretion=sum(z$x_prior*z$y2_discretion),
      client_trigger=if(sample=="icb")sum(z$trigger10) else NA_integer_,
      patrons=length(unique(z$patron_cow)), clients=length(unique(z$client_cow)),
      years=paste(range(z$year),collapse="-"))
  }
}
write.csv(do.call(rbind,out),"Output/control_ladder.csv",row.names=FALSE,na="")
write.csv(do.call(rbind,flow),"Output/control_coverage.csv",row.names=FALSE,na="")
