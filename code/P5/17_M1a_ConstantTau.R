# Freeze the Extended model's log-tau slope at zero in its existing JAGS graph.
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
repo_check_paths(vapply(c("code/common/model_source.R","code/common/m1a_prediction.R",
  "outputs/P5/M1a_Extended_ExternalSD/P5_SD_matched.csv",
  "outputs/P5/M1a_Extended_ExternalSD/parameter_draws.rds",
  "outputs/P4/ExternalSD_6416/train_game_ids.csv","outputs/P4/Holdout_3209/holdout_metadata.csv"),repo_path,""))
setwd(.repo_root)
library(rjags)
library(coda)
source("code/common/model_source.R")
train_path <- "outputs/P5/M1a_Extended_ExternalSD/P5_SD_matched.csv"
hold_path <- "outputs/P4/Holdout_3209/holdout_metadata.csv"
train <- read.csv(train_path)
stopifnot(identical(train$id,read.csv("outputs/P4/ExternalSD_6416/train_game_ids.csv")$id),
          nrow(train)==6416L,!anyDuplicated(train$id))
held <- read.csv(hold_path)
stopifnot(nrow(held)==3209L,!anyDuplicated(held$id),!length(intersect(held$id,train$id)))
original <- readRDS("outputs/P5/M1a_Extended_ExternalSD/parameter_draws.rds")
model <- model_declarations("code/P5/03_M1a_Extended_ExternalSD.R","model_D_calibrated")[[1L]]
center <- mean(log(train$n_2022))
stopifnot(identical(model,original$model),isTRUE(all.equal(center,original$x_center,tolerance=1e-9)))
jags_data <- list(N=nrow(train),y=train$average_2022,x=log(train$n_2022)-center,
                  v_obs=train$sd_hist^2/train$n_2022,b_tau=0)
out <- "outputs/P5/M1a_ConstantTau"
dir.create(out,recursive=TRUE,showWarnings=FALSE)
posterior <- file.path(out,"parameter_draws.rds")
args <- commandArgs(TRUE)
smoke <- "--smoke" %in% args
if (!"--saved" %in% args) {
  if (!smoke && file.exists(posterior)) stop("Posterior already exists. Use --saved to rescore it.")
  chains <- if (smoke) 2L else 4L
  inits <- lapply(seq_len(chains),function(k)
    list(.RNG.name="base::Mersenne-Twister",.RNG.seed=20261122L+k))
  print(system.time({
    fit <- jags.model(textConnection(model),data=jags_data,inits=inits,
      n.chains=chains,n.adapt=if (smoke) 100L else 1000L,quiet=TRUE)
    update(fit,if (smoke) 100L else 3000L,progress.bar="none")
    samples <- coda.samples(fit,c("alpha","gamma","a_tau"),n.iter=if (smoke) 300L else 3000L,progress.bar="none")
  }))
  stopifnot(all(is.finite(as.matrix(samples))))
  if (!smoke) {
    draws <- cbind(as.matrix(samples),b_tau=0)
    d <- coda::gelman.diag(samples,multivariate=FALSE,autoburnin=FALSE)$psrf
    ess <- coda::effectiveSize(samples)
    write.csv(data.frame(parameter=names(ess),rhat=d[names(ess),"Point est."],ess=unname(ess)),
              file.path(out,"convergence.csv"),row.names=FALSE)
    saveRDS(list(draws=draws,ids=train$id,x_center=center,model=model,fixed_b_tau=0,
                 train_md5=unname(tools::md5sum(train_path))),posterior)
  }
}
if (!smoke) {
  source("code/common/m1a_prediction.R")
  obj <- readRDS(posterior)
  stopifnot(identical(obj$ids,train$id),identical(obj$fixed_b_tau,0),identical(obj$x_center,center),
            identical(obj$train_md5,unname(tools::md5sum(train_path))))
  p <- m1a_predict_holdout(m1a_holdout_draws(obj$draws,1000L),"D",held,center,seed=6106)
  write.csv(data.frame(id=held$id,n=held$n,observed_average=held$observed_average,
      sd_hist=held$sd_hist,log_density=p$lpd,lower95=p$lower,upper95=p$upper,covered95=p$covered),
    file.path(out,"holdout.csv"),row.names=FALSE)
}
