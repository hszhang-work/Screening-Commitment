# Run from the repository root. Remove entire historical groups to reveal
# concentration rather than generate alternative observations or significance tests.
source("Analysis/firth.R")
d <- read.csv("Data/treaties.csv", na.strings="NA")
samples <- list(full=d, icb=subset(d,!is.na(trigger10)))
result <- list()
estimate <- function(data, terms, focal, outcome, spec, group, key, dropped) {
  kept <- data[!dropped, ]
  fit <- firth_logit(model.matrix(reformulate(terms),kept),kept[[outcome]],focal)
  data.frame(sample=spec,term=focal,outcome=outcome,omit_group=group,omit_id=key,
             removed=sum(dropped),n=nrow(kept),exposed=sum(kept[[focal]]),
             events=sum(kept[[outcome]]),estimate=fit$estimate,
             lo=fit$lo,hi=fit$hi,p=fit$p)
}
for(spec in names(samples)) {
  data <- samples[[spec]]
  focal <- if(spec=="full") "x_prior" else "trigger10"
  terms <- c("x_prior", if(spec=="icb") "trigger10", "log_ratio","post1945")
  for(y in c("y1_conditions","y2_discretion")) {
    fits <- list()
    add_fit <- function(group,key,excluded) {
      fits[[length(fits)+1L]] <<- estimate(data,terms,focal,y,spec,group,key,excluded)
    }
    add_fit("none","none",rep(FALSE,nrow(data)))
    for(p in sort(unique(data$patron_cow))) {
      add_fit("patron",as.character(p),data$patron_cow==p)
    }
    if(spec=="icb") {
      crises_by_treaty <- strsplit(as.character(data$trigger_crisno),"|",fixed=TRUE)
      ids <- sort(unique(as.integer(unlist(crises_by_treaty))))
      for(id in ids[!is.na(ids)]) {
        contains <- vapply(crises_by_treaty, function(v) as.character(id) %in% v, logical(1))
        add_fit("trigger_crisis",as.character(id),contains)
      }
      postwar_europe <- with(data,year>=1945 & year<=1949 & 
        patron_cow>=200 & patron_cow<=399 & client_cow>=200 & client_cow<=399)
      add_fit("period_region","European dyads, 1945-49",postwar_europe)
    }
    result[[length(result)+1L]] <- do.call(rbind,fits)
  }
}
out <- do.call(rbind,result)
stopifnot(all(is.finite(out$estimate)),all(out$lo>0),all(out$lo<=out$estimate),
          all(out$hi>=out$estimate))
dir.create("Output",showWarnings=FALSE)
write.csv(out,"Output/history_influence.csv",row.names=FALSE)
