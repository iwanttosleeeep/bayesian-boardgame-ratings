# Matched-cohort runner and scoring using the existing M0 model and likelihood.
m0_matched <- function(smoke, seed, chains, iterations, burn, thin) {
  source(repo_path("code/P2/M0_prepare.R"), local = TRUE)
  paths <- c(training = "dev_subsample.csv", holdout = "comparison_sample.csv",
             training_ids = "outputs/P4/ExternalSD_6416/train_game_ids.csv",
             holdout_ids = "outputs/P4/Holdout_3209/holdout_metadata.csv")
  paths[] <- vapply(paths, repo_path, "")
  train_ids <- read.csv(paths["training_ids"])$id
  held <- read.csv(paths["holdout_ids"])
  stopifnot(length(train_ids) == 6416L, nrow(held) == 3209L,
            !length(intersect(train_ids, held$id)))
  train <- m0_prepare(paths["training"], ids = train_ids)
  hold <- m0_prepare(paths["holdout"], ids = held$id, recipe = train$recipe)
  stopifnot(identical(train$ids, train_ids), identical(hold$ids, held$id),
            identical(hold$y, held$observed_average))
  set.seed(seed)
  print(system.time(jags <- fit_m0_jags(train$y, train$X,
    n_chains = if (smoke) 2L else chains,
    n_iter = if (smoke) 500L else iterations,
    n_burn = if (smoke) 100L else burn, thin = thin, seed = seed)))
  if (smoke) return(invisible(jags))
  set.seed(seed)
  gibbs <- fit_m0_gibbs(train$y, train$X, n_chains = chains,
                      n_iter = iterations, n_burn = burn, thin = thin, seed = seed)


  out <- repo_path("outputs/P2/Matched_6416")
  validation <- repo_path("outputs/P2/Matched_6416/appendix")
  dir.create(validation, recursive = TRUE, showWarnings = FALSE)
  saveRDS(jags, file.path(out, "posterior_jags.rds"))
  saveRDS(gibbs, file.path(validation, "posterior_gibbs.rds"))
  saveRDS(list(training_ids = train$ids, holdout_ids = hold$ids, recipe = train$recipe,
               md5 = setNames(unname(tools::md5sum(paths)), names(paths))),
          file.path(out, "inputs.rds"))
  write.csv(data.frame(id = train$ids), file.path(out, "train_game_ids.csv"), row.names = FALSE)
  diag_table <- function(fit, label) {
    d <- m0_diagnostics(fit, label)
    data.frame(parameter = names(d$rhat), rhat = unname(d$rhat), ess = unname(d$ess[names(d$rhat)]))
  }
  jd <- diag_table(jags, "JAGS")
  write.csv(jd, file.path(out, "convergence.csv"), row.names = FALSE)
  write.csv(diag_table(gibbs, "Gibbs"), file.path(validation, "convergence_gibbs.csv"), row.names = FALSE)
  write.csv(m0_compare(gibbs, jags), file.path(validation, "jags_vs_gibbs.csv"), row.names = FALSE)
  stopifnot(max(jd$rhat) <= 1.01, min(jd$ess) >= 400)

  predictive <- m0_balanced_draws(jags, 250L)
  ll <- m0_pointwise_loglik(predictive, hold$y, hold$X)
  mx <- apply(ll, 2, max)
  log_density <- mx + log(colMeans(exp(sweep(ll, 2, mx, "-"))))
  means <- predictive[, seq_len(ncol(hold$X)), drop = FALSE] %*% t(hold$X)
  set.seed(seed)
  simulation <- matrix(rnorm(length(means), means, sqrt(predictive[, "sigma2"])),
                       nrow = nrow(means))
  intervals <- apply(simulation, 2, quantile, c(.025, .975), names = FALSE)
  write.csv(data.frame(id = hold$ids, n = held$n, observed_average = hold$y,
                       log_density = log_density, lower95 = intervals[1, ],
                       upper95 = intervals[2, ],
                       covered95 = hold$y >= intervals[1, ] & hold$y <= intervals[2, ]),
            file.path(out, "holdout.csv"), row.names = FALSE)
}

m0_balanced_draws <- function(fit, n) {
  selected <- lapply(fit, function(chain) {
    index <- round(seq(1, nrow(chain), length.out = n))
    stopifnot(!anyDuplicated(index))
    as.matrix(chain)[index, , drop = FALSE]
  })
  do.call(rbind, selected)
}
