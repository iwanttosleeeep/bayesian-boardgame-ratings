# Diagnostics follow posterior 1.8.1: rhat(), ess_bulk(), ess_tail(),
# mcse_mean() and mcse_sd(), based on Vehtari et al. (2021).
# Use the package when available; otherwise apply the same algorithms in base R.

p3_split_chains <- function(x) {
  x <- as.matrix(x)
  n <- nrow(x)
  stopifnot(n >= 4L, n %% 2L == 0L)
  half <- n %/% 2L
  cbind(x[seq_len(half), , drop = FALSE],
        x[(half + 1L):n, , drop = FALSE])
}

p3_z_scale <- function(x) {
  dims <- dim(x)
  ranks <- rank(as.vector(x), ties.method = "average")
  z <- qnorm((ranks - 3 / 8) / (length(ranks) - 2 * 3 / 8 + 1))
  if (is.null(dims)) return(as.vector(z))
  array(z, dim = dims)
}

p3_rhat_basic <- function(x) {
  x <- as.matrix(x)
  n <- nrow(x)
  chain_mean <- colMeans(x)
  chain_var <- apply(x, 2, var)
  var_between <- n * var(chain_mean)
  var_within <- mean(chain_var)
  sqrt((var_between / var_within + n - 1) / n)
}

p3_rhat <- function(x) {
  bulk <- p3_rhat_basic(p3_z_scale(p3_split_chains(x)))
  folded <- p3_rhat_basic(p3_z_scale(p3_split_chains(abs(x - median(x)))))
  max(bulk, folded)
}

p3_autocovariance <- function(x) {
  n <- length(x)
  variance <- var(x)
  if (variance == 0) return(rep(0, n))
  padded_length <- 2L * n
  centered <- c(x - mean(x), rep(0, padded_length - n))
  autocovariance <- Re(fft(Mod(fft(centered))^2, inverse = TRUE)[seq_len(n)])
  autocovariance / autocovariance[1] * variance * (n - 1) / n
}

p3_ess <- function(x) {
  x <- as.matrix(x)
  n_chains <- ncol(x)
  n_iterations <- nrow(x)
  if (n_iterations < 3L || anyNA(x) || any(!is.finite(x)) ||
      length(unique(as.vector(x))) == 1L) return(NA_real_)
  autocovariances <- apply(x, 2, p3_autocovariance)
  autocovariance_means <- rowMeans(autocovariances)
  mean_var <- autocovariance_means[1] * n_iterations / (n_iterations - 1)
  var_plus <- mean_var * (n_iterations - 1) / n_iterations
  if (n_chains > 1L) var_plus <- var_plus + var(colMeans(x))

  rho_hat_t <- rep(0, n_iterations)
  t <- 0L
  rho_hat_even <- 1
  rho_hat_odd <- 1 - (mean_var - autocovariance_means[t + 2L]) / var_plus
  rho_hat_t[t + 1L] <- rho_hat_even
  rho_hat_t[t + 2L] <- rho_hat_odd
  while (t < nrow(autocovariances) - 5L &&
         !is.nan(rho_hat_even + rho_hat_odd) &&
         rho_hat_even + rho_hat_odd > 0) {
    t <- t + 2L
    rho_hat_even <- 1 - (mean_var - autocovariance_means[t + 1L]) / var_plus
    rho_hat_odd <- 1 - (mean_var - autocovariance_means[t + 2L]) / var_plus
    if (rho_hat_even + rho_hat_odd >= 0) {
      rho_hat_t[t + 1L] <- rho_hat_even
      rho_hat_t[t + 2L] <- rho_hat_odd
    }
  }
  max_t <- t
  if (rho_hat_even > 0) rho_hat_t[max_t + 1L] <- rho_hat_even

  t <- 0L
  while (t <= max_t - 4L) {
    t <- t + 2L
    if (rho_hat_t[t + 1L] + rho_hat_t[t + 2L] >
        rho_hat_t[t - 1L] + rho_hat_t[t]) {
      rho_hat_t[t + 1L] <- (rho_hat_t[t - 1L] + rho_hat_t[t]) / 2
      rho_hat_t[t + 2L] <- rho_hat_t[t + 1L]
    }
  }

  sample_size <- n_chains * n_iterations
  tau_hat <- -1 + 2 * sum(rho_hat_t[seq_len(max_t)]) + rho_hat_t[max_t + 1L]
  tau_bound <- 1 / log10(sample_size)
  if (tau_hat < tau_bound) tau_hat <- tau_bound
  sample_size / tau_hat
}

p3_ess_quantile <- function(x, probability) {
  cutoff <- quantile(x, probability, names = FALSE)
  indicator <- if (probability > 0.5) x >= cutoff else x <= cutoff
  p3_ess(p3_split_chains(indicator))
}

p3_ess_mean <- function(x) p3_ess(p3_split_chains(x))

p3_mcse_sd <- function(x) {
  values <- as.vector(x)
  centered <- values - mean(values)
  squared <- centered^2
  ess <- p3_ess_mean(squared)
  expected_variance <- mean(squared)
  variance_of_variance <- mean((squared - expected_variance)^2) / ess
  sqrt(variance_of_variance / expected_variance / 4)
}

p3_base_diagnostics <- function(post) {
  draws <- as.matrix(post$draws)
  n_saved <- nrow(draws) %/% 4L
  stopifnot(nrow(draws) == n_saved * 4L,
            identical(post$chain, rep(1:4, each = n_saved)))
  results <- lapply(seq_len(ncol(draws)), function(j) {
    x <- vapply(1:4, function(chain) draws[post$chain == chain, j],
                numeric(n_saved))
    c(
      rhat = p3_rhat(x),
      ess_bulk = p3_ess(p3_split_chains(p3_z_scale(x))),
      ess_tail = min(p3_ess_quantile(x, 0.05), p3_ess_quantile(x, 0.95)),
      mcse_mean = sd(x) / sqrt(p3_ess_mean(x)),
      mcse_sd = p3_mcse_sd(x)
    )
  })
  data.frame(
    variable = colnames(draws),
    do.call(rbind, results),
    row.names = NULL
  )
}

p3_package_diagnostics <- function(post) {
  n_saved <- nrow(post$draws) %/% 4L
  draws_array <- array(
    NA_real_,
    dim = c(n_saved, 4L, ncol(post$draws)),
    dimnames = list(iteration = NULL, chain = NULL, variable = colnames(post$draws))
  )
  for (chain in 1:4) {
    draws_array[, chain, ] <- post$draws[post$chain == chain, , drop = FALSE]
  }
  draws_array <- posterior::as_draws_array(draws_array)
  posterior::summarise_draws(
    draws_array, "rhat", "ess_bulk", "ess_tail", "mcse_mean", "mcse_sd"
  )
}

p3_has_posterior <- tryCatch(
  requireNamespace("posterior", quietly = TRUE),
  error = function(e) FALSE
)

posterior_diagnostics <- function(post) {
  if (p3_has_posterior) p3_package_diagnostics(post) else p3_base_diagnostics(post)
}

diagnostic_method <- if (p3_has_posterior) {
  paste0("posterior ", as.character(packageVersion("posterior")))
} else {
  "base R implementation of posterior 1.8.1 algorithms (package DLL blocked by local application control)"
}
