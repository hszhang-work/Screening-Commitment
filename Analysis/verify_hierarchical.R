# Independent numerical check of the hierarchical slopes: integrate patron
# effects with Gaussian quadrature, then integrate 4–5 coefficients and the
# log group scale by importance sampling. No HMC draws are used.
study <- read.csv("Data/treaties.csv")
main <- subset(read.csv("Output/hierarchical_effects.csv"), prior=="reference" & sample %in% c("full","icb_plus"))
normal_rule <- function(nodes) {
  jacobi <- matrix(0,nodes,nodes)
  jacobi[cbind(seq_len(nodes-1),2:nodes)] <- sqrt(seq_len(nodes-1))
  out <- eigen(jacobi+t(jacobi), symmetric=TRUE)
  keep <- out$vectors[1,]!=0
  list(z=out$values[keep], log_weight=log(out$vectors[1,keep]^2))
}
check_fit <- function(k) {
  set.seed(4421 + 37*k)
  spec <- unique(main[c("sample","outcome")])[k,]
  d <- if(spec$sample=="full") study else subset(study,!is.na(trigger10))
  predictors <- c("x_prior",if(spec$sample=="icb_plus")"trigger10","log_ratio","post1945")
  x <- scale(as.matrix(d[predictors]),center=TRUE,scale=FALSE)
  x[,"log_ratio"] <- x[,"log_ratio"]/sd(d$log_ratio)
  x <- cbind(intercept=1,x)
  ysign <- 2*d[[spec$outcome]]-1
  dim <- ncol(x)+1
  prior_sd <- c(2,rep(1.5,ncol(x)-1))
  q40 <- normal_rule(40); q72 <- normal_rule(72)
  logposterior <- function(theta, rule) {
    fixed <- drop(x%*%head(theta,-1))
    u <- exp(theta[dim])*rule$z
    vals <- -outer(fixed,u,"+")*ysign
    log_p <- -pmax(vals,0)-log1p(exp(-abs(vals)))
    log_like <- sweep(rowsum(log_p,d$patron_cow),2,rule$log_weight,"+")
    largest <- apply(log_like,1,max)
    sum(largest + log(rowSums(exp(log_like-largest)))) +
      sum(dnorm(head(theta,-1),sd=prior_sd,log=TRUE)) +
      dnorm(exp(theta[dim]),log=TRUE)+theta[dim]
  }
  fit <- optim(rep(0,dim),function(v)-logposterior(v,q40),method="BFGS",hessian=TRUE)
  stopifnot(fit$convergence==0)
  scale <- solve(fit$hessian)*1.1
  proposal <- chol(scale)
  n <- 10000L
  df <- 6
  normal <- matrix(rnorm(n*dim),n,dim)
  scores <- normal/sqrt(rchisq(n,df)/df)
  candidates <- sweep(scores%*%proposal,2,fit$par,"+")
  logproposal <- -0.5*(df+dim)*log1p(rowSums(scores*scores)/df)
  # Additive constants in the log density cancel in the normalized weights.
  lp <- apply(candidates,1,logposterior,rule=q72)
  w <- exp((lp-logproposal)-max(lp-logproposal)); w <- w/sum(w)
  ess <- 1/sum(w^2)
  stopifnot(ess>800,max(w)<.02)
  do.call(rbind,lapply(intersect(c("x_prior","trigger10"),predictors),function(term) {
    beta <- candidates[,match(term,colnames(x))]
    order <- order(beta)
    med <- beta[order[which(cumsum(w[order])>=.5)[1]]]
    ref <- main[main$sample==spec$sample & main$outcome==spec$outcome & main$term==term,]
    posterior_sd <- sqrt(sum(w*(beta-sum(w*beta))^2))
    data.frame(spec,term=term,importance_ess=ess,max_normalized_weight=max(w),
               importance_OR=exp(med),hmc_OR=ref$odds_ratio,
               median_gap_posterior_sd=abs(med-log(ref$odds_ratio))/posterior_sd)
  }))
}
cores <- if(.Platform$OS.type=="windows") 1L else as.integer(Sys.getenv("HIERARCHICAL_CORES","4"))
checks <- do.call(rbind,parallel::mclapply(1:4,check_fit,mc.cores=cores))
stopifnot(nrow(checks)==6, max(checks$median_gap_posterior_sd)<.12)
write.csv(checks,"Output/hierarchical_validation.csv",row.names=FALSE)
