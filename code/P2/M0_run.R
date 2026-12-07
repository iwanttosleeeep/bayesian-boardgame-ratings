# ============================================================
# P2 / M0: main runner -- self-test first, then real data
# Run this file top-to-bottom. Two modes:
#   MODE = "selftest"  : simulated data with KNOWN beta / sigma2.
#                       Verifies the hand-written Gibbs recovers truth.
#                       Use this tonight -- no external data needed.
#   MODE = "real"      : real BGG data. Training sample is
#                       dev_subsample.csv at repository root (agreed formal training set).
# See README.md for the run checklist.
# ============================================================

# Locate the checkout from Rscript, source(), RStudio or an explicit root.
.launch_dir <- getwd()
.repo_hints <- c(Sys.getenv("BOARDGAME_REPO_ROOT", unset=""),
  vapply(rev(sys.frames()), function(f) if (is.null(f$ofile)) "" else dirname(f$ofile), ""),
  dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value=TRUE))), .launch_dir)
if (requireNamespace("rstudioapi", quietly=TRUE) && rstudioapi::isAvailable())
  .repo_hints <- c(.repo_hints, dirname(rstudioapi::getActiveDocumentContext()$path))
.repo_helper <- NULL
for (.start in unique(.repo_hints[nzchar(.repo_hints)])) {
  .p <- normalizePath(.start, winslash="/", mustWork=FALSE)
  repeat {
    .candidate <- file.path(.p, "code", "repo_paths.R")
    if (file.exists(.candidate)) { .repo_helper <- .candidate; break }
    .parent <- dirname(.p); if (identical(.parent,.p)) break; .p <- .parent
  }
  if (!is.null(.repo_helper)) break
}
if (is.null(.repo_helper)) stop("Cannot locate code/repo_paths.R; use a full checkout or set BOARDGAME_REPO_ROOT.")
source(.repo_helper, local=TRUE)
repo_check_paths(vapply(c("dev_subsample.csv","code/P2/M0_functions.R","code/P2/M0_prepare.R"), repo_path, ""))

suppressPackageStartupMessages({
  library(coda)
})


source(repo_path("code", "P2", "M0_functions.R"))

# ---- USER SETTINGS -------------------------------------------
MODE     <- "real"         # "selftest" or "real"
SEED     <- 42             # Proposal: seed 42 for all models
N_ITER   <- 12000          # total iterations per chain
N_BURN   <- 2000           # burn-in
THIN     <- 5              # thinning
N_CHAINS <- 4              # Proposal: 4 chains

if (any(c("--matched", "--matched-smoke") %in% commandArgs(TRUE))) {
  source(repo_path("code/P2/M0_matched.R"), local = TRUE)
  m0_matched("--matched-smoke" %in% commandArgs(TRUE), SEED, N_CHAINS, N_ITER, N_BURN, THIN)
} else {

# Settings for MODE = "real"
DATA_PATH <- repo_path("dev_subsample.csv")
Y_COL     <- "average"    # outcome
X_COLS    <- NULL         # NULL = auto-detect (see below). Or e.g. c("log_n", "year_scaled")

# Where outputs go (repo layout)
OUT_DIR <- repo_output_path("outputs", "P2")
FIG_DIR <- repo_output_path("figures")
TAB_DIR <- repo_output_path("tables")
for (d in c(OUT_DIR, FIG_DIR, TAB_DIR)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

# ---- HELPER: convergence summary printed to console ----------
report_conv <- function(mc, label) {
  dg <- m0_diagnostics(mc, label)
  cat("\n== Convergence:", label, "==\n")
  cat(sprintf("  max R-hat = %.4f  (target <= 1.01)\n", dg$rhat_max))
  cat(sprintf("  min ESS   = %.0f   (target >= 400)\n", dg$ess_min))
  ok <- dg$rhat_max <= 1.01 && dg$ess_min >= 400
  cat(if (ok) "  STATUS: converged\n" else "  STATUS: CHECK -- did not meet target\n")
  invisible(dg)
}

# ============================================================
# MODE 1: SELF-TEST on simulated data
# If the sampler is correct, posterior means should sit near the
# true beta and true sigma2, and a 95% interval should cover them.
# ============================================================
if (MODE == "selftest") {
  cat("\n########## SELF-TEST (simulated data) ##########\n")

  set.seed(SEED)
  n_sim <- 600
  p_sim <- 3
  # True parameters: intercept near BGG mean rating 6.4, two slopes.
  beta_true  <- c(6.4, 0.5, -0.3)
  sigma_true <- 0.9
  sigma2_true <- sigma_true^2

  X_sim <- cbind(1,
                 rnorm(n_sim, 0, 1),
                 rnorm(n_sim, 0, 1))
  colnames(X_sim) <- c("(Intercept)", "x1", "x2")
  y_sim <- as.vector(X_sim %*% beta_true) + rnorm(n_sim, 0, sigma_true)

  cat(sprintf("Simulated n=%d, true beta=(%s), true sigma2=%.3f\n",
              n_sim, paste(round(beta_true, 2), collapse = ", "), sigma2_true))

  # --- Fit with the hand-written Gibbs sampler ---
  cat("\nFitting hand-written Gibbs...\n")
  fit_gibbs <- fit_m0_gibbs(y_sim, X_sim, n_chains = N_CHAINS,
                            n_iter = N_ITER, n_burn = N_BURN,
                            thin = THIN, seed = SEED)
  dg_gibbs <- report_conv(fit_gibbs, "SELFTEST / Gibbs")

  # --- Truth-recovery check ---
  g_stats <- summary(fit_gibbs)$statistics
  cat("\n== Truth recovery (Gibbs) ==\n")
  cat(sprintf("  %-12s %8s %8s %8s %8s\n", "param", "truth", "post.mean", "2.5%", "97.5%"))
  for (k in seq_len(p_sim)) {
    cat(sprintf("  %-12s %8.3f %8.3f %8.3f %8.3f\n",
                colnames(X_sim)[k], beta_true[k],
                g_stats[k, "Mean"], g_stats[k, "2.5%"], g_stats[k, "97.5%"]))
  }
  cat(sprintf("  %-12s %8.3f %8.3f %8.3f %8.3f\n",
              "sigma2", sigma2_true,
              g_stats["sigma2", "Mean"], g_stats["sigma2", "2.5%"], g_stats["sigma2", "97.5%"]))
  covered <- all(
    beta_true >= g_stats[seq_len(p_sim), "2.5%"] & beta_true <= g_stats[seq_len(p_sim), "97.5%"]
  ) && sigma2_true >= g_stats["sigma2", "2.5%"] && sigma2_true <= g_stats["sigma2", "97.5%"]
  cat(if (covered) "  All true values inside 95% intervals -> sampler looks correct.\n"
      else "  WARNING: some true values outside 95% intervals -> check the code.\n")

  # --- Fit with JAGS if available, and compare ---
  if (requireNamespace("rjags", quietly = TRUE)) {
    cat("\nFitting JAGS...\n")
    fit_jags <- fit_m0_jags(y_sim, X_sim, n_chains = N_CHAINS,
                            n_iter = N_ITER, n_burn = N_BURN,
                            thin = THIN, seed = SEED)
    report_conv(fit_jags, "SELFTEST / JAGS")
    cat("\n== JAGS vs Gibbs (should agree) ==\n")
    print(m0_compare(fit_gibbs, fit_jags))
  } else {
    cat("\n[rjags not installed -- skipped JAGS. Gibbs self-test still valid.]\n")
  }

  cat("\n########## END SELF-TEST ##########\n")
}

# ============================================================
# MODE 2: REAL DATA
# DATA_PATH points to the file actually used for the fit. Record it
# and the retained game IDs so WAIC comparisons can align rows.
# The fit uses the agreed training sample (dev_subsample.csv).
# ============================================================
if (MODE == "real") {
  cat("\n########## REAL DATA ##########\n")
  source(repo_path("code", "P2", "M0_prepare.R"))

  # Defensive cleaning: P1's file is a raw join, so apply Proposal
  # cleaning rules here instead of feeding dirty values into the model.
  prep <- m0_prepare(DATA_PATH, y_col = Y_COL)
  y <- prep$y
  X <- prep$X

  # Save the exact game IDs used, for cross-model WAIC alignment.
  ids_df <- data.frame(id = prep$ids)
  write.csv(ids_df, file.path(OUT_DIR, "M0_train_game_ids.csv"), row.names = FALSE)
  cat(sprintf("Saved %d training game IDs to outputs/P2/M0_train_game_ids.csv\n",
              nrow(ids_df)))
  cat(sprintf("Data used for this fit: %s (n = %d)\n", DATA_PATH, length(y)))

  cat("\nFitting hand-written Gibbs on real data...\n")
  fit_gibbs <- fit_m0_gibbs(y, X, n_chains = N_CHAINS,
                            n_iter = N_ITER, n_burn = N_BURN,
                            thin = THIN, seed = SEED)
  dg_gibbs <- report_conv(fit_gibbs, "M0 / Gibbs")
  saveRDS(fit_gibbs, file.path(OUT_DIR, "M0_gibbs_draws.rds"))
  saveRDS(dg_gibbs,  file.path(OUT_DIR, "M0_gibbs_diagnostics.rds"))

  # Pointwise log-likelihood for P5's WAIC (save as n_draws x n matrix)
  ll_gibbs <- m0_pointwise_loglik(fit_gibbs, y, X)
  saveRDS(ll_gibbs, file.path(OUT_DIR, "M0_loglik_gibbs.rds"))
  cat(sprintf("Saved pointwise loglik: %d draws x %d obs\n", nrow(ll_gibbs), ncol(ll_gibbs)))

  if (requireNamespace("rjags", quietly = TRUE)) {
    cat("\nFitting JAGS on real data...\n")
    fit_jags <- fit_m0_jags(y, X, n_chains = N_CHAINS,
                            n_iter = N_ITER, n_burn = N_BURN,
                            thin = THIN, seed = SEED)
    dg_jags <- report_conv(fit_jags, "M0 / JAGS")
    saveRDS(fit_jags, file.path(OUT_DIR, "M0_jags_draws.rds"))
    saveRDS(dg_jags,  file.path(OUT_DIR, "M0_jags_diagnostics.rds"))
    ll_jags <- m0_pointwise_loglik(fit_jags, y, X)
    saveRDS(ll_jags, file.path(OUT_DIR, "M0_loglik_jags.rds"))

    cmp <- m0_compare(fit_gibbs, fit_jags)
    write.csv(cmp, file.path(TAB_DIR, "M0_method_comparison.csv"), row.names = FALSE)
    cat("\nSaved JAGS vs Gibbs comparison table.\n")
    print(cmp)
  } else {
    cat("\n[rjags not installed -- JAGS fit and comparison skipped.]\n")
  }

  # Trace plots for the report (300 dpi PNG)
  png(file.path(FIG_DIR, "M0_trace_gibbs.png"), width = 1600, height = 1200, res = 300)
  plot(fit_gibbs, trace = TRUE, density = FALSE, main = "M0 Gibbs trace")
  dev.off()
  cat("Saved trace plot to figures/M0_trace_gibbs.png\n")

  cat("\n########## END REAL DATA ##########\n")
}
}
