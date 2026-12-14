# Dynamic report for the corrected-designer JAGS rerun. No fitting/scoring.
root<-"outputs/P4"
runs<-c("ExternalSD_6416/matched_baseline","ExternalSD_6416/external_sd",
 "baseline_development","sensitivity_s_upper6")
labels<-c("Matched baseline, original s prior","Matched ExternalSD, no common s",
 "6489 baseline, original s prior","6489 upper-6 sensitivity only")
inventory<-list();scales<-list()
for(i in seq_along(runs)) {
 path<-file.path(root,runs[i]);d<-read.csv(file.path(path,"diagnostics.csv"))
 pr<-tail(read.csv(file.path(path,"progress.csv")),1)
 input<-readRDS(file.path(path,"inputs.rds"));memory<-read.csv(file.path(path,"memory_samples.csv"))
 inventory[[i]]<-data.frame(model=labels[i],training_games=input$prep$data$N,
  draws_per_chain=pr$draws_per_chain,max_rhat=max(d$rhat),min_bulk_ESS=min(d$ess_bulk),
  min_tail_ESS=min(d$ess_tail),max_mean_MCSE_over_SD=max(d$mcse_mean_over_sd),
  all_thresholds_pass=all(d$pass),fit_diagnostic_seconds=pr$elapsed,
  sampled_peak_working_set_MiB=max(memory$working_set_MB))
 s<-d[d$parameter %in% c("alpha","tau","sigma_d","s","designer_variance_fraction"),]
 scales[[i]]<-data.frame(model=labels[i],s)
}
dir.create(file.path(root,"rerun_audit"),showWarnings=FALSE)
inventory<-do.call(rbind,inventory);scales<-do.call(rbind,scales)
write.csv(inventory,file.path(root,"rerun_audit/model_diagnostics.csv"),row.names=FALSE)
write.csv(scales,file.path(root,"rerun_audit/scale_summary.csv"),row.names=FALSE)
fmt<-function(x)formatC(x,digits=4,format="f")
lines<-c("# P4 corrected-designer JAGS rerun","",
 "This execution uses corrected root designer credits from main 9cb34066cc70d5a08115e83eea45151ec352608f.",
 "It follows docs/RERUN_JAGS.md and uses the original JAGS model/priors. Existing corrected MH outputs under outputs/designer_correction are an independent appendix, not these JAGS chains.",
 "The owner's original checkout and complete historical posteriors were retained. Only the fresh rerun worktree's prior P4 output directory was moved to a separate backup before execution.","",
 "## Input and implementation checks","",
 "Original quoted designer lists were independently parsed by test_p1_raw_sources.py. All three designer fields and 40 tags agree with raw inputs. IDs/order and all non-designer fields remain unchanged against the owner's original development/holdout CSVs.",
 "Development changed 75 first-designer names and 24 multi_designer flags; holdout changed 32 names and nine flags. See [data change audit](rerun_audit/data_change_audit.json). Training recipes and designer maps were re-estimated for corrected training rows.",
 "Raw source bytes/hashes, historical SD joins and Gaussian implementation tests passed. The new 400-game smoke is an implementation check; its short chains did not meet convergence thresholds and are not used as formal evidence.","",
 "## Formal sampling diagnostics","",
 "Each fit uses four independent chains, 2000 adaptation and 2000 burn-in iterations, then 2000-retained-draw batches (minimum 4000, ceiling 12000). No failed convergence criterion is waived.","",
 "| Model | Games | Retained/chain | Max R-hat | Min bulk / tail ESS | Max MCSE/SD | All pass | Seconds | Sampled peak MiB |",
 "|---|---:|---:|---:|---:|---:|---|---:|---:|")
for(i in seq_len(nrow(inventory))) {
 r<-inventory[i,];lines<-c(lines,paste0("| ",r$model," | ",r$training_games," | ",r$draws_per_chain," | ",
 fmt(r$max_rhat)," | ",round(r$min_bulk_ESS)," / ",round(r$min_tail_ESS)," | ",fmt(r$max_mean_MCSE_over_SD),
 " | ",r$all_thresholds_pass," | ",round(r$fit_diagnostic_seconds,1)," | ",round(r$sampled_peak_working_set_MiB)," |"))
}
lines<-c(lines,"","Fit times include compile/adapt/burn/sample and diagnostics; exports follow. Process memory is sampled, not an absolute bound. Convergence is a numerical check, not proof of model adequacy.","",
 "## Scale parameters","",
 "| Model | Parameter | Posterior mean | 95% credible interval |","|---|---|---:|---|")
for(i in seq_len(nrow(scales))) {r<-scales[i,];lines<-c(lines,paste0("| ",r$model," | ",r$parameter," | ",
 fmt(r$mean)," | [",fmt(r$lower95),", ",fmt(r$upper95),"] |"))}
lines<-c(lines,"","## Matched comparison and holdout","",
 "The primary contrast remains the two 6416-game fits with identical IDs, X, recipe and designer maps. Original prior s~U(.5,3) is retained for baseline; s~U(.5,6) is a separately labelled 6489-game sensitivity.",
 "[Matched coefficient/designer/shrinkage/PPC tables](ExternalSD_6416/comparison/) come from fresh chains. Their 500-draw shared loglik files select 125 real retained rows per chain. Theta is integrated, named designer effects conditioned, anonymous effects independently integrated. These remain development likelihoods, not holdout ELPD.")
hold<-file.path(root,"Holdout_3209/holdout_summary.csv")
if(file.exists(hold)) {
 h<-read.csv(hold);h<-h[h$group=="all",]
 lines<-c(lines,"","Corrected training maps and frozen training preprocessing are reused on the same 3209 SD-matched held-out games. Observed averages are used only for scoring, not prediction inputs or conditional theta.","",
 "| Model | Games | ELPD | 95% predictive coverage | Mean interval width |","|---|---:|---:|---:|---:|")
 for(i in seq_len(nrow(h))) {r<-h[i,];lines<-c(lines,paste0("| ",r$model," | ",r$games," | ",fmt(r$ELPD),
 " | ",fmt(r$coverage_95)," | ",fmt(r$mean_interval_width)," |"))}
 lines<-c(lines,"","[Per-game/paired scores and joint grouped PPC](Holdout_3209/) retain real chain indices and unseen named-designer sharing; anonymous effects remain independent. No independent-game inferential SE is claimed.")
}
prior<-read.csv(file.path(root,"s_prior_comparison/summary.csv"))
lines<-c(lines,"","## Original-s-prior sensitivity (6489 games only)","",
 "These are separately labelled training-summary comparisons, not a new baseline or a holdout-driven choice. Monte Carlo variation remains in the saved latent summaries.","",
 "| Metric | Value |","|---|---:|")
for(i in which(prior$metric %in% c("median_absolute_theta_change","max_absolute_theta_change","rank_spearman","top50_overlap")))
 lines<-c(lines,paste0("| ",prior$metric[i]," | ",fmt(prior$value[i])," |"))
lines<-c(lines,"","## Limits and storage","",
 "Historical SD remains a fixed plug-in of unverified snapshot date. First-listed designer grouping, prior sensitivity, feature-selection caveats, simulation undercoverage and PPC discrepancies remain; no causal designer-ability interpretation is warranted. All holdout comparisons are exploratory after earlier team consultation.",
 "Local-only ignored files include complete chain/RNG checkpoints, inputs, recipes, full latent/likelihood draws and joint holdout predictions. Only explicitly named 500-draw development likelihood shares are eligible binary uploads. Preserve source/execution hashes and source models alongside each output.",
 "The previously delivered M1b_WAIC_6489 directory and historical smoke_record_README.md are retained byte-for-byte as historical records. Their dates, source hashes and chain references describe the earlier execution, not the corrected JAGS fits in this report. Do not substitute that 6489 share for the new matched 6416 shares.",
 "Some evidence paths in those retained historical notes are absent from this fresh worktree. Consult the [historical release](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/tree/9a182fe/outputs/P4) or the owner's preserved local archive; ignored complete posterior files were never repository downloads.",
 "Coordinated six-model comparisons and MH-versus-JAGS appendix updates follow the repository's post-merge process; other owners' fits are not rerun here. Reproduction commands and the corrected-data authority are in ../../docs/RERUN_JAGS.md.")
writeLines(lines,file.path(root,"README.md"),useBytes=TRUE)
matched<-file.path(root,"ExternalSD_6416")
sg<-read.csv(file.path(matched,"comparison/grouped_shrinkage.csv"))
sc<-read.csv(file.path(matched,"comparison/scales.csv"))
mlines<-c("# Corrected-designer JAGS: same-sample M1b versus ExternalSD","",
 "These are newly fitted original JAGS chains on corrected inputs, not the historical PR #5 chains or the independent MH appendix. Both models use the same 6,416 development games, covariates, training recipe and designer mapping.",
 "ExternalSD replaces shared s^2/n with fixed sd_hist^2/n and removes s and its prior. Constant tau, all remaining priors and anonymous-designer handling stay unchanged.","",
 "[Current four-run diagnostics/resources](../README.md), [reproduction and input-correction audit](../../../docs/P4_CORRECTED_JAGS_RERUN.md), [exact training IDs](train_game_ids.csv), [SD match](historical_sd_matched.csv), [source hashes](source_manifest.csv).","",
 "## Scale parameters","","| Parameter | Baseline mean [95% CrI] | ExternalSD mean [95% CrI] | External minus baseline | Change MCSE |","|---|---|---|---:|---:|")
for(i in seq_len(nrow(sc))) {
 r<-sc[i,];interval<-function(suffix) {
  if(is.na(r[[paste0("mean_",suffix)]]))return("removed")
  paste0(fmt(r[[paste0("mean_",suffix)]])," [",fmt(r[[paste0("lower95_",suffix)]]),", ",fmt(r[[paste0("upper95_",suffix)]]),"]")
 }
 mlines<-c(mlines,paste0("| ",r$parameter," | ",interval("baseline")," | ",interval("external")," | ",fmt(r$mean_change)," | ",fmt(r$change_mcse)," |"))
}
mlines<-c(mlines,"","## Rating adjustment","",
 "Absolute adjustment is |posterior mean theta - observed mean|, not predictive error. Balanced summaries use 125 genuine, evenly spaced retained rows per chain; mean-change MCSE is provided separately.","",
 "| Rating-count group | Games | Baseline median absolute adjustment | ExternalSD median absolute adjustment |","|---|---:|---:|---:|")
for(i in seq_len(nrow(sg))) {r<-sg[i,];mlines<-c(mlines,paste0("| ",r$group," | ",r$games," | ",fmt(r$baseline_median_abs_adjustment)," | ",fmt(r$external_median_abs_adjustment)," |"))}
mlines<-c(mlines,"","The listed groups include overlapping summaries and are not an exhaustive partition. Presentation figure bands are a separate disjoint partition.","",
 "[All coefficients](comparison/coefficients.csv), [designer effects and game counts](comparison/designer_effects.csv), [per-game latent changes](comparison/latent_changes.csv), and [development grouped PPC](comparison/PPC_comparison.csv) preserve uncertainty and actual replicated intervals.",
 "[Independent theta/weight/loglik/PPC replay](final_validation.txt) and [all-parameter diagnostic recomputation](../rerun_audit/independent_checks.csv) validate the numerical exports, not model adequacy.","",
 "## Development grouped PPC","",
 "The table checks whether each observed statistic falls inside its saved 95% replicated interval. This is a descriptive model check, not a posterior credible interval for a mean parameter or a model-ranking test.","",
 "| Group | Observed mean in interval: baseline / external | Observed variance | Baseline 95% replicated variance | ExternalSD 95% replicated variance |","|---|---|---:|---|---|")
ppc<-read.csv(file.path(matched,"comparison/PPC_comparison.csv"))
for(i in seq_len(nrow(ppc))) {
 r<-ppc[i,];inside<-function(suffix)r$observed_mean>=r[[paste0("predicted_mean_low_",suffix)]]&&r$observed_mean<=r[[paste0("predicted_mean_high_",suffix)]]
 vint<-function(suffix)paste0("[",fmt(r[[paste0("predicted_variance_low_",suffix)]]),", ",fmt(r[[paste0("predicted_variance_high_",suffix)]]),"]")
 mlines<-c(mlines,paste0("| ",r$group," | ",inside("baseline")," / ",inside("external")," | ",fmt(r$observed_variance)," | ",vint("baseline")," | ",vint("external")," |"))
}
mlines<-c(mlines,"",
 "## Shared likelihoods and storage","",
 "Each model directory contains pointwise_loglik_share.rds (500 draws x 6416 games) and share_draw_index.csv. Rows select 125 evenly spaced retained indices per chain, without random resampling. Index iteration means the 1-based retained row, not an adaptation-inclusive JAGS iteration. Seeds for latent draws are recorded in source/configuration.",
 "Game-average Normal loglik integrates theta, conditions on named training designer effects and integrates independent anonymous effects with extra sigma_d^2 variance. These are training likelihoods, not holdout ELPD or new-designer extrapolation. No final WAIC ranking is calculated.",
 "[File inventory](file_manifest.csv) identifies complete posteriors, inputs, recipes, RNG states and latent/loglik draws as local-only ignored RDS; regenerate using the reproduction commands. The two named 500-draw shares are uploaded. [Supplemental execution dependencies](../rerun_audit/execution_dependencies.csv) and postprocessing_sources.csv complement the original source manifest.","",
 "Historical SD is a fixed plug-in with unverified snapshot date and ignored estimation uncertainty. Constant-tau PPC discrepancies, original-prior sensitivity and historical simulation undercoverage remain limitations; convergence is not model adequacy. Designer effects are conditional associations, not causal rankings.")
writeLines(mlines,file.path(matched,"README.md"),useBytes=TRUE)
cat("PASS: corrected JAGS dynamic report written; no historical numeric prose reused\n")
