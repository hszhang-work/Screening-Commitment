# Run from the project root with the included Data/polity_lags.csv.
source("Analysis/firth.R")
data <- read.csv("Data/treaties.csv")
scores <- read.csv("Data/polity_lags.csv")
stopifnot(!anyDuplicated(scores$atop_id), setequal(data$atop_id,scores$atop_id))
dat <- merge(data,scores,by="atop_id")
stopifnot(all(dat$year==dat$lag_year+1))
complete <- subset(dat,!is.na(joint_democracy))
rows <- list()
for (sample in c("full_common","icb_common")) {
  sub <- if (sample=="full_common") complete else subset(complete,!is.na(trigger10))
  for(y in c("y1_conditions","y2_discretion")) {
    for(adjust in c(FALSE,TRUE)) {
      terms <- c("x_prior","log_ratio","post1945")
      if(sample=="icb_common") terms <- c(terms, "trigger10")
      if(adjust) terms <- c(terms,"joint_democracy")
      fit <- firth_logit(model.matrix(reformulate(terms),sub),sub[[y]],terms)
      rows[[length(rows)+1L]] <- data.frame(sample=sample,regime_adjusted=adjust,outcome=y,
        n=nrow(sub),events=sum(sub[[y]]),joint_democracies=sum(sub$joint_democracy),
        jointly_democratic_events=sum(sub[[y]]*sub$joint_democracy),fit)
    }
  }
}
write.csv(do.call(rbind,rows),"Output/democracy_sensitivity.csv",row.names=FALSE)
