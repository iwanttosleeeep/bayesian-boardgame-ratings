# STAT6106 P5: six-model holdout comparison; base R, no fitting.
# Run from repository root to regenerate tables from the saved fits and predictions.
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
holdout_root <- "outputs/P4/Holdout_3209"
variants <- c(M1b_Baseline="matched_baseline",M1b_ExternalSD="external_sd")
p4_paths <- function(name) file.path(holdout_root,variants,name)
rd <- function(p) read.csv(repo_path(p),stringsAsFactors=FALSE,fileEncoding="UTF-8")
archived_m1a <- "archive/outputs/P5/M1a_Model_Comparison/comparison_holdout_per_game.csv"
repo_check_paths(c(repo_path(c(
  archived_m1a,"outputs/P5/M1a_ConstantTau/holdout.csv","outputs/P2/Matched_6416/holdout.csv",
  "outputs/P2/Matched_6416/inputs.rds","comparison_sample.csv",
  "outputs/P4/ExternalSD_6416/train_game_ids.csv",
  file.path(holdout_root,c("holdout_metadata.csv","holdout_summary.csv","paired_log_predictive_density.csv")),
  p4_paths("holdout_game_predictions.csv"),p4_paths("run_configuration.csv"))),
  p5_input("a_draws",required=FALSE),p5_input("d_draws",required=FALSE),
  p5_input("train",required=FALSE),p5_input("holdout",required=FALSE)))

m0 <- rd("outputs/P2/Matched_6416/holdout.csv")
inputs <- readRDS(repo_path("outputs/P2/Matched_6416/inputs.rds"))
stopifnot(p5_csv_matches(repo_path("comparison_sample.csv"),git_lf_md5=inputs$md5[["holdout"]]),
          identical(inputs$holdout_ids,m0$id),
          identical(inputs$training_ids,rd("outputs/P4/ExternalSD_6416/train_game_ids.csv")$id))
constant <- rd("outputs/P5/M1a_ConstantTau/holdout.csv")
old_m1a <- rd(archived_m1a)
held <- rd(file.path(holdout_root,"holdout_metadata.csv"))
p4_pair <- rd(file.path(holdout_root,"paired_log_predictive_density.csv"))
p4_summary <- rd(file.path(holdout_root,"holdout_summary.csv"))
p4_predictions <- lapply(p4_paths("holdout_game_predictions.csv"),rd)
m1a_held <- read.csv(p5_input("holdout"),fileEncoding="UTF-8")
ids <- held$id
N <- length(ids)
stopifnot(N==3209L,!anyDuplicated(ids),
          all(vapply(c(list(m0,constant,old_m1a,m1a_held),p4_predictions),function(z)
            identical(z$id,ids) && identical(z$n,held$n) &&
            all(z$observed_average==held$observed_average),logical(1))),
          identical(p4_pair[c("id","n","designer_group","designer_name")],
                    held[c("id","n","designer_group","designer_name")]),
          all(m1a_held$sd_hist==held$sd_hist),all(constant$sd_hist==held$sd_hist))
for (p in p4_predictions) stopifnot(identical(p[names(held)],held))

# Recover exactly the intervals used for the archived M1a comparison (script 07).
source(repo_path("code/common/m1a_prediction.R"),local=TRUE)
a <- readRDS(p5_input("a_draws"))
d <- readRDS(p5_input("d_draws"))
p5_training_provenance(a,p5_input("train"))
stopifnot(identical(as.character(a$ids),as.character(inputs$training_ids)))
m1a_baseline <- m1a_predict_holdout(m1a_holdout_draws(as.matrix(a$draws),1000L),"A",held,d$x_center,61060901)
m1a_extended <- m1a_predict_holdout(m1a_holdout_draws(as.matrix(d$draws),1000L),"D",held,d$x_center,61060902)
stopifnot(max(abs(m1a_baseline$lpd-old_m1a$log_density_A))<1e-10,
          max(abs(m1a_extended$lpd-old_m1a$log_density_Extended))<1e-10,
          all(m1a_baseline$covered==old_m1a$covered95_A),
          all(m1a_extended$covered==old_m1a$covered95_Extended),
          identical(p4_predictions[[1]]$log_predictive_density,p4_pair$log_predictive_density_baseline),
          identical(p4_predictions[[2]]$log_predictive_density,p4_pair$log_predictive_density_external))
ll <- cbind(M0=m0$log_density,M1a_Baseline=old_m1a$log_density_A,
  M1a_Extended=old_m1a$log_density_Extended,M1a_ConstantTau=constant$log_density,
  M1b_Baseline=p4_pair$log_predictive_density_baseline,M1b_ExternalSD=p4_pair$log_predictive_density_external)
covered <- cbind(m0$covered95,m1a_baseline$covered,m1a_extended$covered,constant$covered95,
  p4_predictions[[1]]$covered_95,p4_predictions[[2]]$covered_95)
width <- cbind(m0$upper95-m0$lower95,m1a_baseline$upper-m1a_baseline$lower,
  m1a_extended$upper-m1a_extended$lower,constant$upper95-constant$lower95,
  p4_predictions[[1]]$interval_width,p4_predictions[[2]]$interval_width)
stopifnot(all(is.finite(ll)),!anyNA(covered),all(is.finite(width) & width>0))
draws <- c(rep(1000L,4),vapply(p4_paths("run_configuration.csv"),function(path) {
  cfg <- rd(path)
  stopifnot(identical(cfg$chain,1:4),all(cfg$holdout_games==N),all(cfg$retained_draws==4000L))
  sum(cfg$retained_draws)
},integer(1)))

g <- ifelse(held$designer_group %in% c("seen_named","unseen_named"),
  paste0(held$designer_group,":",trimws(held$designer_name)),paste0("anon:",ids))
groups <- split(seq_len(N),held$designer_group)
stopifnot(length(unique(g))==2226L,identical(names(groups),
  c("missing","seen_named","uncredited","unseen_named")))
summarise <- function(i) data.frame(model=colnames(ll),games=length(i),posterior_draws=draws,
  sampler="JAGS",ELPD=colSums(ll[i,,drop=FALSE]),mean_log_predictive_density=colMeans(ll[i,,drop=FALSE]),
  coverage_95=colMeans(covered[i,,drop=FALSE]),mean_interval_width=colMeans(width[i,,drop=FALSE]))
pairs <- combn(seq_len(ncol(ll)),2,simplify=FALSE)
pairwise <- function(i) {
  cluster <- g[i]
  G <- length(unique(cluster))
  do.call(rbind,lapply(pairs,function(p) {
    z <- ll[i,p[2]]-ll[i,p[1]]
    delta <- sum(z)
    se <- sqrt(G/(G-1)*sum(tapply(z-mean(z),cluster,sum)^2))
    data.frame(model_A=colnames(ll)[p[2]],model_B=colnames(ll)[p[1]],
      delta_ELPD_A_minus_B=delta,SE_cluster_approx=se,
      approx95_lower=delta-1.96*se,approx95_upper=delta+1.96*se,clusters=G)
  }))
}
summary <- summarise(seq_len(N))
pair <- pairwise(seq_len(N))
by_designer <- do.call(rbind,lapply(names(groups),function(group)
  data.frame(designer_group=group,summarise(groups[[group]]))))
pairs_by_designer <- do.call(rbind,lapply(names(groups),function(group)
  data.frame(designer_group=group,games=length(groups[[group]]),pairwise(groups[[group]]))))
for (group in c("all",names(groups))) {
  tab <- if (group=="all") summary else subset(by_designer,designer_group==group)
  for (model in names(variants)) {
    expected_group <- if (group=="all") "all" else paste0("designer/",group)
    ref <- p4_summary[p4_summary$model==variants[[model]] & p4_summary$group==expected_group,]
    actual <- tab[tab$model==model,]
    metrics <- c("games","ELPD","mean_log_predictive_density","coverage_95","mean_interval_width")
    stopifnot(nrow(ref)==1L,max(abs(unlist(ref[metrics])-unlist(actual[metrics])))<1e-9)
  }
}
out <- repo_path("outputs/P5/Holdout_Comparison_3209")
dir.create(out,showWarnings=FALSE)
write.csv(summary,file.path(out,"holdout_six_model_summary.csv"),row.names=FALSE)
write.csv(pair,file.path(out,"holdout_six_model_pairs.csv"),row.names=FALSE)
write.csv(by_designer,file.path(out,"holdout_six_model_by_designer.csv"),row.names=FALSE)
write.csv(pairs_by_designer,file.path(out,"holdout_six_model_pairs_by_designer.csv"),row.names=FALSE)
four <- setdiff(colnames(ll),c("M0","M1a_ConstantTau"))
write.csv(subset(summary,model %in% four,select=-sampler),
          file.path(out,"holdout_four_model_summary.csv"),row.names=FALSE)
write.csv(subset(pair,model_A %in% four & model_B %in% four),
          file.path(out,"holdout_pairwise_differences.csv"),row.names=FALSE)
print(summary,row.names=FALSE)
print(pair,row.names=FALSE)
