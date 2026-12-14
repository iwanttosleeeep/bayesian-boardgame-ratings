# Corrected-designer JAGS: same-sample M1b versus ExternalSD

These are newly fitted original JAGS chains on corrected inputs, not the historical PR #5 chains or the independent MH appendix. Both models use the same 6,416 development games, covariates, training recipe and designer mapping.
ExternalSD replaces shared s^2/n with fixed sd_hist^2/n and removes s and its prior. Constant tau, all remaining priors and anonymous-designer handling stay unchanged.

[Current four-run diagnostics/resources](../README.md), [reproduction and input-correction audit](../../../docs/P4_CORRECTED_JAGS_RERUN.md), [exact training IDs](train_game_ids.csv), [SD match](historical_sd_matched.csv), [source hashes](source_manifest.csv).

## Scale parameters

| Parameter | Baseline mean [95% CrI] | ExternalSD mean [95% CrI] | External minus baseline | Change MCSE |
|---|---|---|---:|---:|
| alpha | 6.3727 [6.3272, 6.4181] | 6.3768 [6.3307, 6.4222] | 0.0041 | 0.0003 |
| s | 2.9809 [2.9304, 2.9995] | removed |    NA |    NA |
| sigma_d | 0.4327 [0.4052, 0.4595] | 0.4647 [0.4385, 0.4909] | 0.0320 | 0.0005 |
| tau | 0.4176 [0.4017, 0.4344] | 0.4729 [0.4578, 0.4888] | 0.0553 | 0.0003 |

## Rating adjustment

Absolute adjustment is |posterior mean theta - observed mean|, not predictive error. Balanced summaries use 125 genuine, evenly spaced retained rows per chain; mean-change MCSE is provided separately.

| Rating-count group | Games | Baseline median absolute adjustment | ExternalSD median absolute adjustment |
|---|---:|---:|---:|
| all | 6416 | 0.0549 | 0.0136 |
| n30_40 | 778 | 0.2152 | 0.0699 |
| n30_100 | 2780 | 0.1538 | 0.0469 |
| n100_200 | 1196 | 0.0696 | 0.0162 |
| n1000_5000 | 661 | 0.0046 | 0.0008 |
| n5000plus | 222 | 0.0008 | 0.0001 |

The listed groups include overlapping summaries and are not an exhaustive partition. Presentation figure bands are a separate disjoint partition.

[All coefficients](comparison/coefficients.csv), [designer effects and game counts](comparison/designer_effects.csv), [per-game latent changes](comparison/latent_changes.csv), and [development grouped PPC](comparison/PPC_comparison.csv) preserve uncertainty and actual replicated intervals.
[Independent theta/weight/loglik/PPC replay](final_validation.txt) and [all-parameter diagnostic recomputation](../rerun_audit/independent_checks.csv) validate the numerical exports, not model adequacy.

## Development grouped PPC

The table checks whether each observed statistic falls inside its saved 95% replicated interval. This is a descriptive model check, not a posterior credible interval for a mean parameter or a model-ranking test.

| Group | Observed mean in interval: baseline / external | Observed variance | Baseline 95% replicated variance | ExternalSD 95% replicated variance |
|---|---|---:|---|---|
| n100_200 | TRUE / TRUE | 0.7581 | [0.7096, 0.8133] | [0.7285, 0.8356] |
| n1000_5000 | TRUE / TRUE | 0.5162 | [0.5060, 0.6097] | [0.5534, 0.6784] |
| n30_40 | FALSE / TRUE | 1.1453 | [0.9417, 1.1252] | [0.8691, 1.0308] |
| n5000plus | TRUE / TRUE | 0.3653 | [0.4125, 0.5734] | [0.4633, 0.6520] |

## Shared likelihoods and storage

Each model directory contains pointwise_loglik_share.rds (500 draws x 6416 games) and share_draw_index.csv. Rows select 125 evenly spaced retained indices per chain, without random resampling. Index iteration means the 1-based retained row, not an adaptation-inclusive JAGS iteration. Seeds for latent draws are recorded in source/configuration.
Game-average Normal loglik integrates theta, conditions on named training designer effects and integrates independent anonymous effects with extra sigma_d^2 variance. These are training likelihoods, not holdout ELPD or new-designer extrapolation. No final WAIC ranking is calculated.
[File inventory](file_manifest.csv) identifies complete posteriors, inputs, recipes, RNG states and latent/loglik draws as local-only ignored RDS; regenerate using the reproduction commands. The two named 500-draw shares are uploaded. [Supplemental execution dependencies](../rerun_audit/execution_dependencies.csv) and postprocessing_sources.csv complement the original source manifest.

Historical SD is a fixed plug-in with unverified snapshot date and ignored estimation uncertainty. Constant-tau PPC discrepancies, original-prior sensitivity and historical simulation undercoverage remain limitations; convergence is not model adequacy. Designer effects are conditional associations, not causal rankings.
