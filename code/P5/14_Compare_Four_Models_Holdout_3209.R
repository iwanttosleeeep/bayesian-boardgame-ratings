# STAT6106 P5: six-model holdout comparison; base R, no fitting.
# Run from repository root. Outputs go to a new local reproduction directory.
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
repo_check_paths(c(repo_path("outputs/P5/M1a_ConstantTau/holdout.csv"),
  repo_path("outputs/P2/Matched_6416/holdout.csv"),
  repo_path("archive/outputs/P5/M1a_Model_Comparison/comparison_holdout_per_game.csv"),
  repo_path("outputs/P5/M1a_Extended_ExternalSD/holdout/holdout_game_predictions.csv"),
  repo_path("outputs/P4/Holdout_3209/holdout_metadata.csv"),
  repo_path("outputs/P4/Holdout_3209/paired_log_predictive_density.csv"),
  repo_path("outputs/P4/Holdout_3209/holdout_summary.csv")))

rd <- function(p) read.csv(repo_path(p),stringsAsFactors=FALSE,fileEncoding="UTF-8")
a <- rd("archive/outputs/P5/M1a_Model_Comparison/comparison_holdout_per_game.csv")
b <- rd("outputs/P5/M1a_Extended_ExternalSD/holdout/holdout_game_predictions.csv")
c <- rd("outputs/P4/Holdout_3209/holdout_metadata.csv")
d <- rd("outputs/P4/Holdout_3209/paired_log_predictive_density.csv")
s <- rd("outputs/P4/Holdout_3209/holdout_summary.csv")
m0 <- rd("outputs/P2/Matched_6416/holdout.csv")
inputs <- readRDS(repo_path("outputs/P2/Matched_6416/inputs.rds"))
stopifnot(identical(inputs$md5[["holdout"]],unname(tools::md5sum(repo_path("comparison_sample.csv")))),
          identical(inputs$holdout_ids,m0$id),
          identical(inputs$training_ids,rd("outputs/P4/ExternalSD_6416/train_game_ids.csv")$id))
constant <- rd("outputs/P5/M1a_ConstantTau/holdout.csv")
N <- 3209L
ids <- as.character(a$id)
stopifnot(length(ids)==N,!anyDuplicated(ids),
  all(vapply(list(b,c,d,m0,constant),function(z) identical(as.character(z$id),ids),logical(1))),
  all(a$n==constant$n),all(a$observed_average==constant$observed_average),all(b$sd_hist==constant$sd_hist),
  all(a$n==m0$n),all(a$observed_average==m0$observed_average),
  all(a$n==b$n),all(a$n==c$n),all(a$n==d$n),
  all(a$observed_average==b$observed_average),
  all(a$observed_average==c$observed_average),all(b$sd_hist==c$sd_hist))
ll <- cbind(M0=m0$log_density,M1a_Baseline=a$log_density_A,M1a_Extended=a$log_density_Extended,
  M1a_ConstantTau=constant$log_density,
  M1b_Baseline=d$log_predictive_density_baseline,M1b_ExternalSD=d$log_predictive_density_external)
stopifnot(all(is.finite(ll)))
cov <- c(mean(m0$covered95),mean(a$covered95_A),mean(a$covered95_Extended),mean(constant$covered95),
  s$coverage_95[s$model=="matched_baseline"&s$group=="all"],
  s$coverage_95[s$model=="external_sd"&s$group=="all"])
stopifnot(length(cov)==ncol(ll),all(is.finite(cov)))
fit <- file.path("outputs/P4/ExternalSD_6416",c("matched_baseline","external_sd"),"pointwise_loglik_share.rds")
mh <- vapply(fit, function(path) identical(readRDS(repo_path(path))$sampler,"independence Metropolis-Hastings"), logical(1))
stopifnot(length(unique(mh))==1L)
holdout_runs <- function(mode) {
  if (mh[1]) return(6000L)
  cfg <- rd(file.path("outputs/P4/Holdout_3209",mode,"run_configuration.csv"))
  stopifnot(identical(cfg$chain,1:4), all(cfg$holdout_games==N))
  sum(cfg$retained_draws)
}
summary <- data.frame(model=colnames(ll),games=N,
  posterior_draws=c(rep(1000L,4),holdout_runs("matched_baseline"),holdout_runs("external_sd")),
  sampler=c(rep("JAGS",4),rep(if(mh[1]) "independence MH" else "JAGS",2)),
  ELPD=colSums(ll),mean_log_predictive_density=colMeans(ll),coverage_95=cov)
g <- ifelse(d$designer_group %in% c("seen_named","unseen_named"),
  paste0(d$designer_group,":",trimws(d$designer_name)),paste0("anon:",ids))
G <- length(unique(g))
stopifnot(G==2226L)
pair <- do.call(rbind,lapply(combn(seq_len(ncol(ll)),2,simplify=FALSE),function(p){
  z <- ll[,p[2]]-ll[,p[1]]
  delta <- sum(z)
  se <- sqrt(G/(G-1)*sum(tapply(z-mean(z),g,sum)^2))
  data.frame(model_A=colnames(ll)[p[2]],model_B=colnames(ll)[p[1]],
    delta_ELPD_A_minus_B=delta,SE_cluster_approx=se,
    approx95_lower=delta-1.96*se,approx95_upper=delta+1.96*se,clusters=G)
}))
out <- repo_path("outputs/P5/Holdout_Comparison_3209")
dir.create(out,showWarnings=FALSE)
write.csv(summary,file.path(out,"holdout_six_model_summary.csv"),row.names=FALSE)
write.csv(pair,file.path(out,"holdout_six_model_pairs.csv"),row.names=FALSE)
print(summary,row.names=FALSE);print(pair,row.names=FALSE)
