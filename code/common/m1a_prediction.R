m1a_holdout_draws <- function(z,B) {
  ix <- unique(as.integer(round(seq(1, nrow(z), length.out = B))))
  if (length(ix) != B) stop("Could not select B distinct draws")
  z[ix, , drop = FALSE]
}

# Common predictive distribution integrates over each game's latent theta.
# For Model A, mean_i=alpha and var_i=tau^2+s^2/n_i.
# For External SD, mean_i=alpha+gamma*x_i and
# var_i=exp(2*(a_tau+b_tau*x_i))+sd_hist_i^2/n_i.
m1a_observed_moments <- function(draw, model, n, sd_hist = NULL, x_center = NULL) {
  if (model == "A") {
    mu <- rep(unname(draw["alpha"]), length(n))
    tau2 <- rep(unname(draw["tau"]^2), length(n))
    v <- unname(draw["s"]^2 / n)
  } else {
    x <- log(n) - x_center  # ALWAYS the development center
    mu <- unname(draw["alpha"] + draw["gamma"] * x)
    tau2 <- unname(exp(2 * (draw["a_tau"] + draw["b_tau"] * x)))
    v <- sd_hist^2 / n
  }
  list(mu = mu, tau2 = tau2, v = v, sd_y = sqrt(tau2 + v))
}

log_mean_exp <- function(v) {
  mx <- max(v)
  mx + log(mean(exp(v - mx)))
}

m1a_predict_holdout <- function(z, model, held, x_center, seed) {
  N <- nrow(held)
  B <- nrow(z)
  loglik <- matrix(NA_real_, nrow = N, ncol = B)
  simulated <- matrix(NA_real_, nrow = N, ncol = B)
  set.seed(seed)
  for (b in seq_len(B)) {
    p <- m1a_observed_moments(z[b, ], model, held$n, held$sd_hist, x_center)
    loglik[, b] <- dnorm(held$observed_average, p$mu, p$sd_y, log = TRUE)
    simulated[, b] <- rnorm(N, p$mu, p$sd_y)
  }
  lpd <- apply(loglik, 1, log_mean_exp)
  lower <- apply(simulated, 1, quantile, probs = 0.025, names = FALSE)
  upper <- apply(simulated, 1, quantile, probs = 0.975, names = FALSE)
  list(sim = simulated, lpd = lpd, lower = lower, upper = upper,
       covered = held$observed_average >= lower & held$observed_average <= upper)
}
