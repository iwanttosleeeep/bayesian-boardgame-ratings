# STAT6106 P5: six-model development WAIC, 6416 matched games.
# Postprocessing only; base R; script-based checkout and original-cache discovery.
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
repo_check_paths(c(repo_path("outputs/P5/M1a_ConstantTau/parameter_draws.rds"),
  repo_path("outputs/P2/Matched_6416/posterior_jags.rds"),
  p5_input("train", required=FALSE),
  p5_input("a_draws", required=FALSE),
  p5_input("d_draws", required=FALSE),
  repo_path("outputs/P4/ExternalSD_6416/matched_baseline/pointwise_loglik_share.rds"),
  repo_path("outputs/P4/ExternalSD_6416/external_sd/pointwise_loglik_share.rds")))

base <- .p5_cache
train_path <- p5_input("train", required=FALSE)
a_path <- p5_input("a_draws", required=FALSE)
d_path <- p5_input("d_draws", required=FALSE)
inputs <- c(train_path, a_path, d_path)
if (!all(file.exists(inputs))) stop("Check working directory. Missing:\n", paste(inputs[!file.exists(inputs)], collapse="\n"))
p5_training_provenance(readRDS(a_path), train_path)
train <- read.csv(train_path, stringsAsFactors=FALSE)
a <- readRDS(a_path)
d <- readRDS(d_path)
ids <- as.character(train$id)
N <- length(ids)
y <- train$average_2022
n <- train$n_2022
v <- train$sd_hist^2/n
stopifnot(N==6416L, !anyDuplicated(ids), all(is.finite(y)),
          all(is.finite(n) & n>=30), all(is.finite(v) & v>0),
          identical(as.character(a$ids), ids),
          identical(unname(a$input_md5), unname(tools::md5sum(train_path))),
          isTRUE(all.equal(as.numeric(d$x_center), mean(log(n)), tolerance=1e-9)))
for (term in c("s ~ dunif(0.5, 3)", "tau ~ dt(0, 1, 1) T(0,)", "y[i] ~ dnorm(alpha, prec[i])")) stopifnot(grepl(term,a$model,fixed=TRUE))
for (term in c("gamma ~ dnorm(0, 1)", "a_tau ~ dnorm(log(0.85), 4)", "b_tau ~ dnorm(0, 16)", "v_obs[i]")) stopifnot(grepl(term,d$model,fixed=TRUE))
constant <- readRDS(repo_path("outputs/P5/M1a_ConstantTau/parameter_draws.rds"))
stopifnot(identical(as.character(constant$ids),ids), identical(constant$model,d$model),
          identical(constant$fixed_b_tau,0), all(constant$draws[,"b_tau"]==0),
          isTRUE(all.equal(constant$x_center,d$x_center,tolerance=1e-9)),
          identical(constant$train_md5,unname(tools::md5sum(train_path))))
# The original P5 scripts concatenate four chains of 3000 retained rows.
# Select 125 equally spaced retained rows within each chain, as in P4.
select_draws <- function(fit, params) {
  z <- as.matrix(fit$draws)
  stopifnot(nrow(z)==12000L, all(params %in% colnames(z)), all(is.finite(z[,params,drop=FALSE])))
  within <- as.integer(round(seq(1,3000,length.out=125)))
  idx <- unlist(lapply(0:3,function(k) k*3000L+within))
  stopifnot(length(idx)==500L,!anyDuplicated(idx))
  z[idx,params,drop=FALSE]
}
za <- select_draws(a,c("alpha","s","tau"))
zd <- select_draws(d,c("alpha","gamma","a_tau","b_tau"))
stopifnot(all(za[,"s"]>0),all(za[,"tau"]>0))

# Read the corrected game-by-draw likelihood exports.
# Use the repository copies automatically if they exist in the working directory.
load_p4 <- function(mode, label, external) {
  path <- repo_path("outputs","P4","ExternalSD_6416",mode,"pointwise_loglik_share.rds")
  path <- repo_existing(path,paste("P4",mode,"6416 likelihood"))
  obj <- readRDS(path)
  stopifnot(is.list(obj),identical(dim(obj$loglik),c(500L,6416L)),
            identical(as.character(obj$ids),ids),identical(colnames(obj$loglik),ids),
            is.numeric(obj$loglik),all(is.finite(obj$loglik)),
            nrow(obj$draw_index)==500L,!anyDuplicated(obj$draw_index),
            identical(as.integer(table(obj$draw_index$chain)),rep(125L,4)))
  if (!p5_csv_matches(repo_path("dev_subsample.csv"),obj$train_md5,obj$train_md5_git_lf))
    stop("P4 training CSV MD5 does not match the fitted file or its Git LF blob: ", path)
  baseline <- paste(readLines(repo_path("code/P4/M1b_baseline.bug")),collapse="\n")
  expected <- if (external) sub("s ~ dunif(0.5, 3)","",
    sub("pow(s, 2)/n[i]","v_obs[i]",baseline,fixed=TRUE),fixed=TRUE) else baseline
  retained <- read.csv(repo_path("outputs","P4","ExternalSD_6416",mode,"chain_configuration.csv"))
  expected_indices <- unlist(lapply(retained$retained,function(n)
    as.integer(round(seq(1,n,length.out=125)))))
  stopifnot(identical(obj$sampler,"JAGS"), identical(obj$provenance$model_label,mode),
            identical(obj$model,expected),
            identical(obj$draw_index$chain,rep(retained$chain,each=125)),
            identical(obj$draw_index$iteration,expected_indices))
  cat("PASS:",label,"500 x 6416, ordered IDs, chain indices, training hash and JAGS model\n")
  obj
}

waic_one <- function(ll,model) {
  stopifnot(identical(dim(ll),c(500L,6416L)),all(is.finite(ll)))
  score <- pointwise_waic(ll)
  lppd <- score$lppd; p <- score$penalty; point <- score$point
  list(point=point,penalty=p,tab=data.frame(model=model,games=N,posterior_draws=nrow(ll),
       lppd=sum(lppd),p_waic=sum(p),elpd_waic=sum(lppd-p),WAIC=sum(point),
       SE_WAIC_gamewise_approx=sqrt(N*var(point)),max_pointwise_p_waic=max(p),
       n_pointwise_p_waic_gt_0_4=sum(p>0.4),fraction_pointwise_p_waic_gt_0_4=mean(p>0.4)))
}
source(repo_path("code/common/pointwise_scores.R"),local=TRUE)
source(repo_path("code/common/m1a_prediction.R"),local=TRUE)
source(repo_path("code/P2/M0_functions.R"), local=TRUE)
source(repo_path("code/P2/M0_prepare.R"), local=TRUE)
source(repo_path("code/P2/M0_matched.R"), local=TRUE)
m0 <- readRDS(repo_path("outputs/P2/Matched_6416/posterior_jags.rds"))
m0_inputs <- readRDS(repo_path("outputs/P2/Matched_6416/inputs.rds"))
m0_train <- m0_prepare(repo_path("dev_subsample.csv"), ids=m0_inputs$training_ids)
stopifnot(identical(as.character(m0_train$ids),ids), identical(m0_train$y,y),
          identical(m0_train$recipe,m0_inputs$recipe),
          p5_csv_matches(repo_path("dev_subsample.csv"),git_lf_md5=m0_inputs$md5[["training"]]))
ll_m0 <- m0_pointwise_loglik(m0_balanced_draws(m0,125L),m0_train$y,m0_train$X)
# Use the same observed-rating likelihood for the Extended and constant-tau rows.
m1a_loglik <- function(draws, family) {
  t(vapply(seq_len(nrow(draws)),function(i) {
    p <- m1a_observed_moments(draws[i,],family,n,train$sd_hist,d$x_center)
    dnorm(y,p$mu,p$sd_y,log=TRUE)
  },numeric(N)))
}
zc <- select_draws(constant,c("alpha","gamma","a_tau","b_tau"))
matched_ll <- list(M0=ll_m0, M1a_Baseline=m1a_loglik(za,"A"),
                   M1a_Extended=m1a_loglik(zd,"D"), M1a_ConstantTau=m1a_loglik(zc,"D"))
chain_ids <- setNames(rep(list(rep(1:4,each=125)),length(matched_ll)),names(matched_ll))
for (variant in c("matched_baseline","external_sd")) {
  external <- variant=="external_sd"
  label <- if (external) "M1b_ExternalSD" else "M1b_Baseline"
  p4 <- load_p4(variant,label,external)
  matched_ll[[label]] <- p4$loglik
  chain_ids[[label]] <- p4$draw_index$chain
}
res <- Map(waic_one,matched_ll,names(matched_ll))
for (name in names(res)) res[[name]]$tab$sampler <- "JAGS"

main <- do.call(rbind,lapply(res,`[[`,"tab"))
main$delta_WAIC <- main$WAIC-min(main$WAIC)
main <- main[order(main$WAIC),]; rownames(main) <- NULL
pairs <- combn(names(res),2,simplify=FALSE)
pairwise <- do.call(rbind,lapply(pairs,function(p) {
  delta <- res[[p[2]]]$point-res[[p[1]]]$point
  data.frame(model_A=p[2],model_B=p[1],delta_WAIC_A_minus_B=sum(delta),
             SE_delta_WAIC_gamewise_approx=sqrt(N*var(delta)))
}))
pointwise <- data.frame(id=ids)
for (nm in names(res)) {
  pointwise[[paste0(nm,"_pointwise_WAIC")]] <- res[[nm]]$point
  pointwise[[paste0(nm,"_p_waic")]] <- res[[nm]]$penalty
}
out <- repo_path("outputs/P5/WAIC_Comparison_6416")
dir.create(out,showWarnings=FALSE)
write.csv(main,file.path(out,"WAIC_six_model_summary.csv"),row.names=FALSE)
write.csv(pairwise,file.path(out,"WAIC_six_model_pairwise.csv"),row.names=FALSE)
write.csv(pointwise,file.path(out,"WAIC_six_model_gamewise.csv"),row.names=FALSE)
four_models <- setdiff(names(res),c("M0","M1a_ConstantTau"))
four <- subset(main,model %in% four_models,select=-sampler)
four$delta_WAIC <- four$WAIC-min(four$WAIC)
write.csv(four,file.path(out,"WAIC_four_model_summary.csv"),row.names=FALSE)
write.csv(subset(pairwise,model_A %in% four_models & model_B %in% four_models),
          file.path(out,"WAIC_pairwise_differences.csv"),row.names=FALSE)
write.csv(pointwise[c("id",grep(paste(four_models,collapse="|"),names(pointwise),value=TRUE))],
          file.path(out,"WAIC_gamewise_diagnostics.csv"),row.names=FALSE)
checks <- c(
  "Same 6416 development games; 500 retained draws/model, 125 per chain.",
  "M1a draw selection assumes the original 4 x 3000 chain-concatenated saved matrices.",
  "M1a Extended saved RDS has no ID vector; original local input and training center checked, not an independent RDS-to-ID provenance verification.",
  "All models score the observed game-average rating, integrating game theta.",
  "M1b conditions on learned named-designer effects and integrates independent anonymous effects.",
  "Matched M1b likelihoods are from the final corrected JAGS fits.",
  "Conditional WAIC may be unreliable, especially for singleton designers; not unseen-designer prediction.",
  "p_waic_i > 0.4 is a warning; report counts and proportions, not a definitive ranking.",
  "Gamewise SE assumes independent units and does not account for shared designers; descriptive only.",
  "Do not compare numerical WAIC with the 6489-game table or the count-model WAIC.",
  "Use aligned exploratory holdout results as the primary predictive comparison.",
  "Historical SD timing is unverified and plug-in uncertainty is not propagated."
)
writeLines(checks,file.path(out,"WAIC_six_model_checks.txt"))
writeLines(c("Four-model subset of the current six-model comparison.",checks),
           file.path(out,"WAIC_interpretation_and_checks.txt"))
if ("--loo" %in% commandArgs(TRUE)) {
  if (!requireNamespace("loo",quietly=TRUE)) stop("Install the loo R package for --loo")
  results <- lapply(names(matched_ll),function(label) {
    ll <- matched_ll[[label]]
    chain <- chain_ids[[label]]
    # Relative efficiency uses likelihoods rescaled by a fixed constant per game.
    r_eff <- loo::relative_eff(exp(sweep(ll,2,apply(ll,2,max),"-")),chain_id=chain,cores=1)
    fit <- loo::loo(ll,r_eff=r_eff,cores=1)
    k <- loo::pareto_k_values(fit)
    data.frame(model=label,games=N,posterior_draws=nrow(ll),elpd_loo=fit$estimates["elpd_loo","Estimate"],
      se_elpd_loo=fit$estimates["elpd_loo","SE"],pareto_k_gt_0_7=sum(k>.7),WAIC=res[[label]]$tab$WAIC)
  })
  write.csv(do.call(rbind,results),file.path(out,"PSIS_LOO_6416.csv"),row.names=FALSE)
}
print(main,row.names=FALSE,digits=7)
print(pairwise,row.names=FALSE,digits=7)
cat("\nDONE: ",normalizePath(out),"\n",sep="")
