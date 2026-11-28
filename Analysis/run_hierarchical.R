# From the project root: Rscript Analysis/run_hierarchical.R
# Requires base R and a C++17 compiler. Draws stay in the session's temporary directory.
# Set HIERARCHICAL_CORES to change the parallel task count.
study <- read.csv("Data/treaties.csv")
firth <- read.csv("Output/focal_estimates.csv")
work <- tempfile("hierarchical-")
dir.create(work)
compiler <- Sys.getenv("CXX", if (.Platform$OS.type == "windows") "g++" else "c++")
binary <- file.path(work, if (.Platform$OS.type == "windows") "sampler.exe" else "sampler")
status <- system2(compiler, c("-std=c++17", "-O3", "Analysis/hierarchical_logit.cpp", "-o", shQuote(binary)))
stopifnot(status == 0)
fits <- expand.grid(sample=c("full","icb_plus"), outcome=c("y1_conditions","y2_discretion"),
                    prior=c("reference","tighter_slopes","wider_slopes","wider_patron"),
                    stringsAsFactors=FALSE)
regional_check <- subset(fits, sample=="icb_plus" & prior=="reference")
regional_check$sample <- "exclude_Europe_1945_49"
fits <- rbind(fits,regional_check)
fits$slopes <- c(reference=1.5,tighter_slopes=.75,wider_slopes=2.5,wider_patron=1.5)[fits$prior]
fits$group_sd <- ifelse(fits$prior == "wider_patron", 2, 1)
retained <- 2500L
warmup <- 750L

rank_z <- function(x) {
  z <- qnorm((rank(x, ties.method="average")-3/8)/(length(x)+1/4))
  matrix(z,nrow=nrow(x))
}
split_draws <- function(values) {
  chains <- matrix(values, ncol=4)
  half <- nrow(chains) %/% 2
  cbind(chains[seq_len(half),],tail(chains,half))
}
split_rhat <- function(x) {
  w <- mean(apply(x,2,var))
  sqrt((nrow(x)-1)/nrow(x) + var(colMeans(x))/w)
}
effective <- function(x) {
  n <- nrow(x)
  vars <- apply(x,2,var)
  if(!any(vars)) return(NA_real_)
  variogram_var <- mean(vars)*(n-1)/n + var(colMeans(x))
  covariance <- sapply(seq_len(ncol(x)),function(i) {
    if(vars[i]==0) return(rep(0,n))
    as.numeric(acf(x[,i],lag.max=n-1,plot=FALSE)$acf)*vars[i]*(n-1)/n
  })
  rho <- 1-(mean(vars)-rowMeans(covariance))/variogram_var
  rho[1] <- 1
  even <- seq(2,length(rho),by=2)
  pairs <- rho[even-1]+rho[even]
  stop_at <- which(pairs<=0)
  if(length(stop_at)) pairs <- head(pairs,stop_at[1]-1)
  # Geyer's initial monotone positive pair sequence.
  n*ncol(x) / max(1,-1+2*sum(cummin(pairs)))
}
diagnose <- function(v) {
  x <- split_draws(v); z <- rank_z(x)
  lo <- quantile(x,.05); hi <- quantile(x,.95)
  c(rhat=max(split_rhat(z),split_rhat(rank_z(abs(x-median(x))))),
    ess_bulk=effective(z),ess_tail=min(effective(1*(x<=lo)),effective(1*(x>=hi))))
}
interval <- function(x) unname(quantile(x, c(.5,.025,.975)))
one_fit <- function(k) {
  setting <- fits[k,]
  d <- if(setting$sample=="full") study else subset(study,!is.na(trigger10))
  if(setting$sample=="exclude_Europe_1945_49") {
    early_europe <- with(d,year>=1945 & year<=1949 & patron_cow>=200 & patron_cow<=399 &
                             client_cow>=200 & client_cow<=399)
    d <- d[!early_europe,]
  }
  focus <- if(setting$sample=="full") "x_prior" else "trigger10"
  predictors <- c("x_prior", if(setting$sample!="full") "trigger10", "log_ratio","post1945")
  x <- as.matrix(d[predictors])
  x <- scale(x,center=TRUE,scale=FALSE)
  x[,"log_ratio"] <- x[,"log_ratio"]/sd(d$log_ratio)
  x <- cbind(intercept=1, x)
  d$group <- as.integer(factor(d$patron_cow))-1L
  groups <- length(unique(d$group))
  input <- file.path(work,paste0(k,".in"))
  draws_file <- file.path(work,paste0(k,".draws"))
  stats_file <- file.path(work,paste0(k,".stats"))
  header <- c(nrow(d),ncol(x),groups,match(focus,colnames(x))-1L,
              setting$slopes,setting$group_sd,71003L+k*2029L,warmup,retained)
  cat(header,"\n",file=input)
  write.table(cbind(d[[setting$outcome]],d$group,d[[focus]],x),input,append=TRUE,
              row.names=FALSE,col.names=FALSE)
  status <- system2(binary,shQuote(c(input,draws_file,stats_file)))
  stopifnot(status==0)
  nm <- c("chain",colnames(x),"patron_sd",paste0("u_",sort(unique(d$patron_cow))),
          "risk0","risk1","risk_difference","events","events_exposed","patrons_no_events")
  draws <- read.table(draws_file,col.names=nm,colClasses="numeric")
  stopifnot(nrow(draws)==4*retained)
  chain_stats <- read.table(stats_file,col.names=c("chain","step","mean_acceptance","energy_errors_over_100"))
  diagnostic_vars <- setdiff(names(draws), c("chain","events","events_exposed","patrons_no_events"))
  diag <- data.frame(parameter=diagnostic_vars,t(vapply(draws[diagnostic_vars],diagnose,numeric(3))),row.names=NULL)
  effects <- do.call(rbind,lapply(intersect(c("x_prior","trigger10"),predictors),function(term) {
    odds <- interval(exp(draws[[term]]))
    ref <- firth[firth$spec==setting$sample & firth$outcome==setting$outcome &
                   firth$method=="Firth_profile_OR" & firth$term==term,]
    stopifnot(nrow(ref)==1)
    data.frame(term=term,n=nrow(d),events=sum(d[[setting$outcome]]),patrons=groups,
               odds_ratio=odds[1],or_low=odds[2],or_high=odds[3],
               prob_positive=mean(draws[[term]]>0),
               firth_or=ref$estimate,firth_low=ref$lo,firth_high=ref$hi)
  }))
  quantities <- do.call(rbind,lapply(c("risk0","risk1","risk_difference","patron_sd"),function(q) {
    val <- interval(draws[[q]])
    data.frame(term=focus,quantity=q,median=val[1],low=val[2],high=val[3])
  }))
  y <- d[[setting$outcome]]
  obs <- c(events=sum(y),events_exposed=sum(y*d[[focus]]),
           patrons_no_events=sum(tapply(y,d$group,sum)==0))
  ppc <- do.call(rbind,lapply(names(obs),function(q) {
    val <- interval(draws[[q]])
    data.frame(term=focus,statistic=q,observed=unname(obs[q]),median=val[1],low=val[2],high=val[3],
               prob_replicate_ge_observed=mean(draws[[q]] >= obs[q]))
  }))
  lapply(list(effects=effects,standardized=quantities,diagnostics=diag,ppc=ppc,chains=chain_stats),
         function(tab) cbind(setting[rep(1,nrow(tab)),],tab,row.names=NULL))
}
cores <- if(.Platform$OS.type=="windows") 1L else as.integer(Sys.getenv("HIERARCHICAL_CORES","4"))
ans <- parallel::mclapply(seq_len(nrow(fits)),one_fit,mc.cores=cores)
stopifnot(!any(vapply(ans,inherits,logical(1),"try-error")))
for (nm in names(ans[[1]])) {
  write.csv(do.call(rbind,lapply(ans, "[[", nm)),paste0("Output/hierarchical_",nm,".csv"),row.names=FALSE)
}
