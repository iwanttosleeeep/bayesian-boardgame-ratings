args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args)) normalizePath(args[1], winslash = "/") else getwd()
setwd(root)
source("code/P3/posterior_diagnostics.R")

design <- readRDS("outputs/P3/M2_design.rds")
stopifnot(length(design$y) == 19440L, !anyDuplicated(design$id),
          design$source_file == "data_clean.csv", design$source_rows == 21631L)

messages <- c(
  "P3 corrected-designer original-pipeline rerun with extended NB chains",
  "PASS: design has 19,440 unique games from corrected data_clean.csv"
)
if (file.exists("SOURCE_COMMIT.txt")) {
  messages <- c(messages, paste("Source commit:", readLines("SOURCE_COMMIT.txt", n = 1)))
}

dictionary <- read.csv("outputs/P3/M2_parameter_dictionary.csv", check.names = FALSE)
labels <- setNames(dictionary$label, dictionary$parameter)
terms <- setNames(dictionary$term, dictionary$parameter)
expected_per_chain <- c(Poisson = 1000L, NB = 2000L, NB_wide = 2000L)

diagnostics_cache <- list()
for (label in c("Poisson", "NB", "NB_wide")) {
  post <- readRDS(paste0("outputs/P3/M2_", label, "_posterior.rds"))
  expected <- expected_per_chain[[label]]
  stopifnot(nrow(post$draws) == 4L * expected,
            identical(post$chain, rep(1:4, each = expected)),
            all(is.finite(post$draws)))
  if (label != "NB_wide") {
    stopifnot(post$run$implementation == "Preconditioned MALA",
              post$run$source_script == "code/P3/02b_fit_M2_source.R")
  }
  if (label == "Poisson") stopifnot(post$run$n_iter_per_chain == 6000L)
  if (label == "NB") stopifnot(post$run$n_iter_per_chain == 12000L)

  diagnostics <- posterior_diagnostics(post)
  stopifnot(identical(diagnostics$variable, colnames(post$draws)),
            all(is.finite(diagnostics$rhat)),
            all(is.finite(diagnostics$ess_bulk)),
            all(is.finite(diagnostics$ess_tail)),
            all(is.finite(diagnostics$mcse_mean)))
  diagnostics_cache[[label]] <- diagnostics
  convergence <- data.frame(
    parameter = diagnostics$variable,
    rhat = diagnostics$rhat,
    ess = diagnostics$ess_bulk,
    bulk_ess = diagnostics$ess_bulk,
    tail_ess = diagnostics$ess_tail,
    mcse_mean = diagnostics$mcse_mean,
    mcse_sd = diagnostics$mcse_sd,
    row.names = NULL
  )
  write.csv(convergence, paste0("tables/P3/M2_", label, "_convergence.csv"),
            row.names = FALSE)

  out <- data.frame(
    model = label,
    parameter = colnames(post$draws),
    term = unname(terms[colnames(post$draws)]),
    label = unname(labels[colnames(post$draws)]),
    posterior_mean = colMeans(post$draws),
    posterior_sd = apply(post$draws, 2, sd),
    q025 = apply(post$draws, 2, quantile, 0.025),
    median = apply(post$draws, 2, median),
    q975 = apply(post$draws, 2, quantile, 0.975),
    rhat = convergence$rhat,
    ess = convergence$ess,
    bulk_ess = convergence$bulk_ess,
    tail_ess = convergence$tail_ess,
    mcse_mean = convergence$mcse_mean,
    mcse_sd = convergence$mcse_sd,
    row.names = NULL
  )
  write.csv(out, paste0("tables/P3/M2_", label, "_posterior_summary.csv"),
            row.names = FALSE)
  if (label != "NB_wide") {
    effects <- out[!out$parameter %in% c("alpha", "r"), ]
    effects$rr_q025 <- exp(effects$q025)
    effects$rr_median <- exp(effects$median)
    effects$rr_q975 <- exp(effects$q975)
    write.csv(effects, paste0("tables/P3/M2_", label, "_effects.csv"),
              row.names = FALSE)
    yrep <- readRDS(paste0("outputs/P3/M2_", label, "_ppc_replicates.rds"))
    stopifnot(identical(dim(yrep), c(50L, 19440L)), all(is.finite(yrep)))
    messages <- c(messages, paste0(
      "PASS: ", label, " PPC is a finite 50 x 19,440 matrix"
    ))
  }
  messages <- c(messages, sprintf(
    "PASS: %s has four chains and %s retained draws; %s",
    label, format(nrow(post$draws), big.mark = ",", scientific = FALSE),
    diagnostic_method
  ))
}

waic <- read.csv("tables/P3/M2_WAIC.csv")
difference <- read.csv("tables/P3/M2_WAIC_difference.csv")
delta <- waic$waic[waic$model == "NB"] - waic$waic[waic$model == "Poisson"]
stopifnot(isTRUE(all.equal(delta, difference$delta_waic, tolerance = 1e-10)))
messages <- c(messages, "PASS: paired WAIC difference agrees with the WAIC summary")

waic_one <- function(loglik) {
  centre <- apply(loglik, 2, max)
  lppd <- centre + log(colMeans(exp(sweep(loglik, 2, centre, "-"))))
  p_waic <- apply(loglik, 2, var)
  c(waic = -2 * sum(lppd - p_waic), p_waic = sum(p_waic))
}

stability <- list()
for (label in c("Poisson", "NB")) {
  post <- readRDS(paste0("outputs/P3/M2_", label, "_posterior.rds"))
  cache_path <- paste0("outputs/P3/M2_", label, "_pointwise_loglik.rds")
  stopifnot(file.exists(cache_path))
  loglik <- readRDS(cache_path)
  stopifnot(nrow(loglik) == nrow(post$draws),
            ncol(loglik) == length(design$y), all(is.finite(loglik)))
  small_index <- unlist(lapply(1:4, function(chain) {
    index <- which(post$chain == chain)
    index[unique(round(seq(1, length(index), length.out = 100)))]
  }))
  small <- waic_one(loglik[small_index, , drop = FALSE])
  full <- waic[waic$model == label, ]
  stopifnot(nrow(full) == 1L, full$posterior_draws == nrow(post$draws))
  stability[[label]] <- data.frame(
    model = label,
    waic_400_draws = unname(small["waic"]),
    waic_full_draws = full$waic,
    waic_change = full$waic - unname(small["waic"]),
    p_waic_400_draws = unname(small["p_waic"]),
    p_waic_full_draws = full$p_waic,
    posterior_draws = nrow(post$draws),
    row.names = NULL
  )
  rm(loglik)
  gc()
}
stability <- do.call(rbind, stability)
rownames(stability) <- NULL
write.csv(stability, "tables/P3/M2_WAIC_stability.csv", row.names = FALSE)
messages <- c(messages,
              "PASS: WAIC stability compares 100 draws per chain with every retained draw")

for (label in c("Poisson", "NB", "NB_wide")) {
  diagnostics <- diagnostics_cache[[label]]
  messages <- c(messages, sprintf(
    paste0("%s diagnostics: max rank-normalized split R-hat %.6f; ",
           "min bulk ESS %.1f; min tail ESS %.1f; max mean MCSE %.6f"),
    label, max(diagnostics$rhat), min(diagnostics$ess_bulk),
    min(diagnostics$ess_tail), max(diagnostics$mcse_mean)
  ))
}

effects <- read.csv("tables/P3/M2_NB_effects.csv")
multi <- effects[effects$term == "multi_designer", ]
stopifnot(nrow(multi) == 1L)
messages <- c(messages, sprintf(
  "NB multiple-designer pre-truncation mean ratio: median %.6f; 95%% CI [%.6f, %.6f]",
  multi$rr_median, multi$rr_q025, multi$rr_q975
))
messages <- c(messages, sprintf(
  "WAIC: NB %.3f (%s draws); Poisson %.3f (%s draws)",
  waic$waic[waic$model == "NB"],
  format(waic$posterior_draws[waic$model == "NB"], big.mark = ",", scientific = FALSE),
  waic$waic[waic$model == "Poisson"],
  format(waic$posterior_draws[waic$model == "Poisson"], big.mark = ",", scientific = FALSE)
))
messages <- c(messages,
              "Exponentiated coefficients are ratios of the pre-truncation mean parameter mu, not ratios of expected observed counts",
              "Pointwise log-likelihood caches are local intermediates and are not committed",
              paste(capture.output(sessionInfo()), collapse = "\n"))

writeLines(messages, "outputs/P3/P3_rerun_validation.txt", useBytes = TRUE)
cat(paste(messages, collapse = "\n"), "\n")
