# Firth logistic regression with constrained penalized profile-likelihood intervals.
# Profiling fixes one coefficient but retains the full design determinant in
# the Jeffreys penalty. Uses base R; no additional solver is needed.
firth_logit <- function(x, y, profile_terms, confidence = .95) {
  stopifnot(all(y %in% 0:1), qr(x)$rank == ncol(x), is.numeric(x))
  components <- function(beta) {
    eta <- drop(x %*% beta)
    mu <- plogis(eta)
    w <- mu * plogis(-eta)
    wx <- x * sqrt(w)
    ch <- tryCatch(chol(crossprod(wx)), error = function(e) NULL)
    if (is.null(ch)) return(list(value = 1e100, grad = rep(0, ncol(x))))
    # Compute diag(W^.5 X I^-1 X' W^.5) without forming an n by n hat matrix.
    leverage <- rowSums(t(forwardsolve(t(ch), t(wx)))^2)
    ll <- sum(y*eta - pmax(eta,0) - log1p(exp(-abs(eta))))
    list(value = -(ll + sum(log(diag(ch)))),
         grad = -drop(crossprod(x, y-mu + leverage*(.5-mu))))
  }
  fit <- optim(rep(0, ncol(x)), function(b) components(b)$value,
               function(b) components(b)$grad, method="BFGS",
               control=list(reltol=1e-12, maxit=600))
  stopifnot(fit$convergence == 0, max(abs(components(fit$par)$grad)) < .002)
  profile_one <- function(j) {
    mle <- fit$par[j]
    fixed_value <- function(value) {
      full <- function(free) {
        b <- fit$par
        b[j] <- value
        b[-j] <- free
        b
      }
      m <- optim(fit$par[-j], function(b) components(full(b))$value,
                 function(b) components(full(b))$grad[-j], method="BFGS",
                 control=list(reltol=1e-12, maxit=600))
      stopifnot(m$convergence == 0)
      m$value
    }
    crit <- qchisq(confidence,1)
    root <- function(b) 2*(fixed_value(b)-fit$value)-crit
    bound <- function(sign) {
      distance <- 1
      while(root(mle + sign*distance) < 0 && distance < 64) distance <- distance*2
      uniroot(root, sort(c(mle, mle+sign*distance)), tol=1e-7)$root
    }
    null <- max(0, 2*(fixed_value(0)-fit$value))
    c(estimate=exp(mle), lo=exp(bound(-1)), hi=exp(bound(1)),
      p=pchisq(null,1,lower.tail=FALSE))
  }
  indices <- match(profile_terms, colnames(x))
  stopifnot(!anyNA(indices))
  ans <- as.data.frame(t(vapply(indices, profile_one, numeric(4))))
  ans$term <- profile_terms
  ans
}
