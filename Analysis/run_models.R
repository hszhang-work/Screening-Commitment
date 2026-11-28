# From the project root: Rscript Analysis/run_models.R
source("Analysis/firth.R")
dir.create("Output", showWarnings=FALSE)
d <- read.csv("Data/treaties.csv", na.strings="NA")
stopifnot(nrow(d) == 108, !anyDuplicated(d$atop_id))
# Check Firth implementation against the exact half-cell correction in
# a saturated 2-by-2 model.
xt <- c(0,0,0,0,0,1,1,1,1,1,1)
yt <- c(1,1,0,0,0,1,0,0,0,0,0)
test <- firth_logit(model.matrix(~xt),yt,"xt")
stopifnot(abs(test$estimate - (1.5/5.5)/(2.5/3.5)) < 1e-5,
          test$lo < test$estimate, test$lo < 1, test$hi > 1)

covered <- subset(d, !is.na(trigger10))
specs <- list(
  full = list(data=d, terms=c("x_prior","log_ratio","post1945")),
  icb_base = list(data=covered, terms=c("x_prior","log_ratio","post1945")),
  icb_plus = list(data=covered, terms=c("x_prior","trigger10","log_ratio","post1945")),
  state_years = list(data=subset(covered,client_state_years10==10),
                     terms=c("x_prior","trigger10","log_ratio","post1945")),
  non_US = list(data=subset(d,patron_cow!=2),terms=c("x_prior","log_ratio","post1945")),
  non_Ankara = list(data=subset(d,!atop_id %in% c(3355,3360,3365)),
                    terms=c("x_prior","log_ratio","post1945")),
  linear_time = list(data=d,terms=c("x_prior","log_ratio","trend_decades")),
  exclude_Europe_1945_49 = list(
    data=subset(covered, !(year >= 1945 & year <= 1949 & patron_cow >= 200 &
                            patron_cow <= 399 & client_cow >= 200 & client_cow <= 399)),
    terms=c("x_prior","trigger10","log_ratio","post1945"))
)
# Cluster-robust linear probability models as a scale- and dependence-sensitivity
# check. CR1 sandwich, t critical values with G-1 degrees of freedom.
cluster_lpm <- function(fit, group, terms) {
  x <- model.matrix(fit)
  bread <- chol2inv(chol(crossprod(x)))
  u <- rowsum(x * residuals(fit), group, reorder=FALSE)
  g <- nrow(u)
  n <- nrow(x)
  v <- bread %*% crossprod(u) %*% bread * (g/(g-1)) * ((n-1)/(n-ncol(x)))
  b <- coef(fit)[terms]
  se <- setNames(sqrt(diag(v)), colnames(x))[terms]
  stopifnot(all(is.finite(se)), all(se > 0))
  cut <- qt(.975,g-1)
  data.frame(term=terms,estimate=100*b,lo=100*(b-cut*se),hi=100*(b+cut*se),
             p=2*pt(-abs(b/se),g-1),row.names=NULL)
}
out <- list()
for(name in names(specs)) {
  spec <- specs[[name]]
  dat <- spec$data
  for (y in c("y1_conditions","y2_discretion")) {
    model <- reformulate(spec$terms,y)
    mat <- model.matrix(model,dat)
    ans <- firth_logit(mat,dat[[y]],spec$terms)
    rows <- list(Firth_profile_OR=ans)
    fit <- lm(model,dat)
    focal <- intersect(c("x_prior","trigger10"),spec$terms)
    rows$LPM_CR1_patron_pp <- cluster_lpm(fit,dat$patron_cow,focal)
    rows$LPM_CR1_client_pp <- cluster_lpm(fit,dat$client_cow,focal)
    for (method in names(rows)) {
      out[[length(out)+1L]] <- data.frame(spec=name,outcome=y,method=method,
        n=nrow(dat),events=sum(dat[[y]]),patrons=length(unique(dat$patron_cow)),
        clients=length(unique(dat$client_cow)),rows[[method]],row.names=NULL)
    }
  }
}
results <- do.call(rbind,out)
write.csv(results,"Output/models.csv",row.names=FALSE)
write.csv(subset(results,term %in% c("x_prior","trigger10") & method=="Firth_profile_OR"),
          "Output/focal_estimates.csv",row.names=FALSE)
# Print descriptives on the same scale as the two research questions.
strata <- list(full_x=d, icb_trigger=covered, complete_trigger=subset(covered,client_state_years10==10))
counts <- list()
for(name in names(strata)) {
 data <- strata[[name]]
 term <- if(name=="full_x") "x_prior" else "trigger10"
 for(value in 0:1) {
   ds <- data[data[[term]]==value,]
   counts[[length(counts)+1L]] <- data.frame(sample=name,term=term,value=value,n=nrow(ds),
     y1=sum(ds$y1_conditions),y2=sum(ds$y2_discretion),adversary=sum(ds$cond_adversary),
     geography=sum(ds$cond_geography),unprovoked=sum(ds$cond_unprovoked))
 }
}
write.csv(do.call(rbind,counts),"Output/counts.csv",row.names=FALSE)
print(subset(results,method=="Firth_profile_OR" & term%in%c("x_prior","trigger10")),
      row.names=FALSE,digits=3)

# Assess the feasibility of an incident-exposure design. A newly starting
# cooperation spell can only be compared among dyads without a qualifying
# agreement at t-11; measure capabilities before the exposure window.
risk_set <- subset(d,prior_at_tminus11==0 & is.finite(log_ratio_tminus11))
risk_set$patron_group <- ifelse(risk_set$patron_cow==2,"US",
                                ifelse(risk_set$patron_cow==365,"Russia_USSR","other"))
risk_set$ratio_band <- ifelse(risk_set$log_ratio_tminus11 >= log(10),"10_or_more","below_10")
strata <- split(risk_set,interaction(risk_set$post1945,risk_set$patron_group,
                                    risk_set$ratio_band,drop=TRUE))
overlap <- do.call(rbind,lapply(strata,function(s) data.frame(
  post1945=s$post1945[1],patron_group=s$patron_group[1],ratio_band=s$ratio_band[1],
  exposed=sum(s$x_prior),unexposed=sum(1-s$x_prior))))
overlap$both <- overlap$exposed>0 & overlap$unexposed>0
write.csv(overlap,"Output/design_overlap.csv",row.names=FALSE)
audit <- rbind(
  c(nrow(d),sum(d$x_prior)),c(sum(d$prior_at_tminus11==0),sum(d$prior_at_tminus11==0 & d$x_prior==1)),
  c(nrow(risk_set),sum(risk_set$x_prior)),c(sum((overlap$exposed+overlap$unexposed)[overlap$both]),
                                          sum(overlap$exposed[overlap$both])))
write.csv(data.frame(stage=c("signed_treaties","no_prior_at_tminus11",
  "observed_pre_window_power","common_era_patron_group_power_band"),N=audit[,1],exposed=audit[,2]),
  "Output/design_audit.csv",row.names=FALSE)
stopifnot(all(is.finite(results$estimate)), all(is.finite(results$lo)),
          all(is.finite(results$hi)),all(results$estimate >= results$lo),
          all(results$estimate <= results$hi), all(results$p >= 0 & results$p<=1))
writeLines(capture.output(sessionInfo()),"Output/R_session.txt")

# Exact common-odds comparisons within protector and, separately, within
# protector and broad period. Only informative strata contribute. These
# conditional associations are a check on time-invariant patron differences.
within_models <- list()
for (exposure in c("x_prior","trigger10")) {
  if(exposure == "x_prior") dat <- d else dat <- covered
  for(y in c("y1_conditions","y2_discretion")) {
    for(controls in c("patron","patron_and_period")) {
      groups <- dat$patron_cow
      if(controls == "patron_and_period") groups <- interaction(groups,dat$post1945)
      strata <- split(dat,groups,drop=TRUE)
      informative <- Filter(function(s) length(unique(s[[exposure]])) == 2 &&
                                      length(unique(s[[y]])) == 2, strata)
      grid <- array(unlist(lapply(informative,function(s)
        table(factor(s[[exposure]],0:1),factor(s[[y]],0:1)))),
                    dim=c(2,2,length(informative)))
      test <- mantelhaen.test(grid, exact=TRUE)
      within_models[[length(within_models)+1L]] <- data.frame(
        exposure=exposure,outcome=y,controls=controls,n=sum(grid),strata=length(informative),
        informative_strata=paste(names(informative),collapse="|"),
        estimate=unname(test$estimate),lo=test$conf.int[1],hi=test$conf.int[2],p=test$p.value)
    }
  }
}
write.csv(do.call(rbind,within_models),"Output/within_patron.csv",row.names=FALSE)

# Directly test the difference between the two adjusted risk differences.
# Each treaty contributes one paired difference in outcomes; separate
# significance levels for the outcome-specific regressions cannot test this.
gaps <- list()
for (name in c("full","icb_plus","exclude_Europe_1945_49")) {
  spec <- specs[[name]]
  dat <- spec$data
  dat$gap <- dat$y1_conditions - dat$y2_discretion
  fit <- lm(reformulate(spec$terms, "gap"),dat)
  focal <- intersect(c("x_prior","trigger10"),spec$terms)
  for (cluster in c("patron_cow","client_cow")) {
    a <- cluster_lpm(fit,dat[[cluster]],focal)
    gaps[[length(gaps)+1L]] <- data.frame(spec=name,cluster=cluster,n=nrow(dat),
                                         groups=length(unique(dat[[cluster]])),a)
  }
}
write.csv(do.call(rbind,gaps),"Output/paired_outcomes.csv",row.names=FALSE)
