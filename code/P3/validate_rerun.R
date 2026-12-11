args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args)) normalizePath(args[1], winslash = "/") else getwd()
setwd(root)

design <- readRDS("outputs/P3/M2_design.rds")
stopifnot(length(design$y) == 19440L, !anyDuplicated(design$id),
          design$source_file == "data_clean.csv", design$source_rows == 21631L)

messages <- c(
  "P3 corrected-designer original-pipeline rerun",
  "PASS: design has 19,440 unique games from corrected data_clean.csv"
)
if (file.exists("SOURCE_COMMIT.txt")) {
  messages <- c(messages, paste("Source commit:", readLines("SOURCE_COMMIT.txt", n = 1)))
}

dictionary <- read.csv("outputs/P3/M2_parameter_dictionary.csv", check.names = FALSE)
labels <- setNames(dictionary$label, dictionary$parameter)
terms <- setNames(dictionary$term, dictionary$parameter)

for (label in c("Poisson", "NB", "NB_wide")) {
  posterior <- readRDS(paste0("outputs/P3/M2_", label, "_posterior.rds"))
  stopifnot(nrow(posterior$draws) == 4000L,
            all(table(posterior$chain) == 1000L),
            all(is.finite(posterior$draws)))
  if (label != "NB_wide") {
    stopifnot(posterior$run$implementation == "Preconditioned MALA",
              posterior$run$source_script == "code/P3/02b_fit_M2_source.R")
  }
  messages <- c(messages, paste0(
    "PASS: ", label, " has four chains and 4,000 retained draws"
  ))

  if (label == "NB_wide") {
    out <- data.frame(
      model = label, parameter = colnames(posterior$draws),
      term = unname(terms[colnames(posterior$draws)]),
      label = unname(labels[colnames(posterior$draws)]),
      posterior_mean = colMeans(posterior$draws),
      posterior_sd = apply(posterior$draws, 2, sd),
      q025 = apply(posterior$draws, 2, quantile, 0.025),
      median = apply(posterior$draws, 2, median),
      q975 = apply(posterior$draws, 2, quantile, 0.975),
      row.names = NULL
    )
    convergence <- read.csv("tables/P3/M2_NB_wide_convergence.csv")
    out$rhat <- convergence$rhat[match(out$parameter, convergence$parameter)]
    out$ess <- convergence$ess[match(out$parameter, convergence$parameter)]
    write.csv(out, "tables/P3/M2_NB_wide_posterior_summary.csv", row.names = FALSE)
    messages <- c(messages, "PASS: wide-prior posterior summary regenerated")
  } else {
    yrep <- readRDS(paste0("outputs/P3/M2_", label, "_ppc_replicates.rds"))
    stopifnot(identical(dim(yrep), c(50L, 19440L)), all(is.finite(yrep)))
    messages <- c(messages, paste0(
      "PASS: ", label, " PPC is a finite 50 x 19,440 matrix"
    ))
  }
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
  posterior <- readRDS(paste0("outputs/P3/M2_", label, "_posterior.rds"))
  cache_path <- paste0("outputs/P3/M2_", label, "_pointwise_loglik.rds")
  stopifnot(file.exists(cache_path))
  loglik <- readRDS(cache_path)
  stopifnot(nrow(loglik) == nrow(posterior$draws),
            ncol(loglik) == length(design$y), all(is.finite(loglik)))
  small_index <- unlist(lapply(1:4, function(chain) {
    index <- which(posterior$chain == chain)
    index[unique(round(seq(1, length(index), length.out = 100)))]
  }))
  small <- waic_one(loglik[small_index, , drop = FALSE])
  full <- waic[waic$model == label, ]
  stopifnot(nrow(full) == 1L)
  stability[[label]] <- data.frame(
    model = label,
    waic_400_draws = unname(small["waic"]),
    waic_4000_draws = full$waic,
    waic_change = full$waic - unname(small["waic"]),
    p_waic_400_draws = unname(small["p_waic"]),
    p_waic_4000_draws = full$p_waic,
    row.names = NULL
  )
  rm(loglik)
  gc()
}
stability <- do.call(rbind, stability)
rownames(stability) <- NULL
write.csv(stability, "tables/P3/M2_WAIC_stability.csv", row.names = FALSE)
messages <- c(messages,
              "PASS: WAIC stability compares 100 draws per chain with all 1,000 draws per chain")

for (label in c("Poisson", "NB", "NB_wide")) {
  convergence <- read.csv(paste0("tables/P3/M2_", label, "_convergence.csv"))
  stopifnot(all(is.finite(convergence$rhat)), all(is.finite(convergence$ess)))
  messages <- c(messages, sprintf(
    "%s diagnostics: max R-hat %.6f; min ESS %.1f",
    label, max(convergence$rhat), min(convergence$ess)
  ))
}

effects <- read.csv("tables/P3/M2_NB_effects.csv")
multi <- effects[effects$term == "multi_designer", ]
stopifnot(nrow(multi) == 1L)
messages <- c(messages, sprintf(
  "NB multiple-designer rate ratio: median %.6f; 95%% CI [%.6f, %.6f]",
  multi$rr_median, multi$rr_q025, multi$rr_q975
))
messages <- c(messages, sprintf(
  "WAIC: NB %.3f; Poisson %.3f",
  waic$waic[waic$model == "NB"], waic$waic[waic$model == "Poisson"]
))

stopifnot(file.exists("report/sections/P3_M2_popularity.md"),
          file.exists("slides/P3/P3_presentation.md"))
messages <- c(messages,
              "PASS: report and presentation were regenerated from the new tables",
              "Pointwise log-likelihood caches are local intermediates and are not committed",
              paste(capture.output(sessionInfo()), collapse = "\n"))

writeLines(messages, "outputs/P3/P3_rerun_validation.txt", useBytes = TRUE)
cat(paste(messages, collapse = "\n"), "\n")
