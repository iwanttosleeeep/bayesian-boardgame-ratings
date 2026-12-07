# Use the original M0 regression likelihood with independent weak priors.
m0_weak_prior_model <- function(sigma_prior = "half_normal") {
  model <- m0_jags_model()
  sigma_prior <- match.arg(sigma_prior, c("half_normal", "uniform"))
  model <- sub("for (k in 1:p) {\n      beta[k] ~ dnorm(0, tau / v0)     # precision = tau / v0",
               "beta[1] ~ dnorm(6.5, 0.25)\n    for (k in 2:p) {\n      beta[k] ~ dnorm(0, 1)",
               model, fixed = TRUE)
  residual_prior <- switch(sigma_prior,
    half_normal = "sigma ~ dnorm(0, 1) T(0,)",
    uniform = "sigma ~ dunif(0, 5)")
  sub("tau    ~ dgamma(a0, b0)            # shape/rate",
      paste0(residual_prior, "\n    tau <- pow(sigma, -2)"), model, fixed = TRUE)
}
