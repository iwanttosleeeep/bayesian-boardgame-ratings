# P4 corrected-designer JAGS rerun

This execution uses corrected root designer credits from main 9cb34066cc70d5a08115e83eea45151ec352608f.
It follows docs/RERUN_JAGS.md and uses the original JAGS model/priors. Existing corrected MH outputs under outputs/designer_correction are an independent appendix, not these JAGS chains.
The owner's original checkout and complete historical posteriors were retained. Only the fresh rerun worktree's prior P4 output directory was moved to a separate backup before execution.

## Input and implementation checks

Original quoted designer lists were independently parsed by test_p1_raw_sources.py. All three designer fields and 40 tags agree with raw inputs. IDs/order and all non-designer fields remain unchanged against the owner's original development/holdout CSVs.
Development changed 75 first-designer names and 24 multi_designer flags; holdout changed 32 names and nine flags. See [data change audit](rerun_audit/data_change_audit.json). Training recipes and designer maps were re-estimated for corrected training rows.
Raw source bytes/hashes, historical SD joins and Gaussian implementation tests passed. The new 400-game smoke is an implementation check; its short chains did not meet convergence thresholds and are not used as formal evidence.

## Formal sampling diagnostics

Each fit uses four independent chains, 2000 adaptation and 2000 burn-in iterations, then 2000-retained-draw batches (minimum 4000, ceiling 12000). No failed convergence criterion is waived.

| Model | Games | Retained/chain | Max R-hat | Min bulk / tail ESS | Max MCSE/SD | All pass | Seconds | Sampled peak MiB |
|---|---:|---:|---:|---:|---:|---|---:|---:|
| Matched baseline, original s prior | 6416 | 4000 | 1.0027 | 1386 / 2844 | 0.0269 | TRUE | 1004.6 | 3324 |
| Matched ExternalSD, no common s | 6416 | 4000 | 1.0020 | 1322 / 3093 | 0.0275 | TRUE | 960.1 | 3339 |
| 6489 baseline, original s prior | 6489 | 4000 | 1.0025 | 1487 / 3162 | 0.0260 | TRUE | 1050.1 | 3236 |
| 6489 upper-6 sensitivity only | 6489 | 4000 | 1.0033 | 1293 / 2583 | 0.0279 | TRUE | 917.5 | 3233 |

Fit times include compile/adapt/burn/sample and diagnostics; exports follow. Process memory is sampled, not an absolute bound. Convergence is a numerical check, not proof of model adequacy.

## Scale parameters

| Model | Parameter | Posterior mean | 95% credible interval |
|---|---|---:|---|
| Matched baseline, original s prior | alpha | 6.3727 | [6.3272, 6.4181] |
| Matched baseline, original s prior | s | 2.9809 | [2.9304, 2.9995] |
| Matched baseline, original s prior | sigma_d | 0.4327 | [0.4052, 0.4595] |
| Matched baseline, original s prior | tau | 0.4176 | [0.4017, 0.4344] |
| Matched baseline, original s prior | designer_variance_fraction | 0.5177 | [0.4709, 0.5609] |
| Matched ExternalSD, no common s | alpha | 6.3768 | [6.3307, 6.4222] |
| Matched ExternalSD, no common s | sigma_d | 0.4647 | [0.4385, 0.4909] |
| Matched ExternalSD, no common s | tau | 0.4729 | [0.4578, 0.4888] |
| Matched ExternalSD, no common s | designer_variance_fraction | 0.4912 | [0.4509, 0.5299] |
| 6489 baseline, original s prior | alpha | 6.3813 | [6.3369, 6.4255] |
| 6489 baseline, original s prior | s | 2.9793 | [2.9239, 2.9994] |
| 6489 baseline, original s prior | sigma_d | 0.4403 | [0.4132, 0.4666] |
| 6489 baseline, original s prior | tau | 0.4175 | [0.4009, 0.4344] |
| 6489 baseline, original s prior | designer_variance_fraction | 0.5264 | [0.4807, 0.5692] |
| 6489 upper-6 sensitivity only | alpha | 6.3842 | [6.3399, 6.4285] |
| 6489 upper-6 sensitivity only | s | 4.0256 | [3.7739, 4.2838] |
| 6489 upper-6 sensitivity only | sigma_d | 0.3950 | [0.3648, 0.4240] |
| 6489 upper-6 sensitivity only | tau | 0.3757 | [0.3566, 0.3956] |
| 6489 upper-6 sensitivity only | designer_variance_fraction | 0.5249 | [0.4711, 0.5733] |

## Matched comparison and holdout

The primary contrast remains the two 6416-game fits with identical IDs, X, recipe and designer maps. Original prior s~U(.5,3) is retained for baseline; s~U(.5,6) is a separately labelled 6489-game sensitivity.
[Matched coefficient/designer/shrinkage/PPC tables](ExternalSD_6416/comparison/) come from fresh chains. Their 500-draw shared loglik files select 125 real retained rows per chain. Theta is integrated, named designer effects conditioned, anonymous effects independently integrated. These remain development likelihoods, not holdout ELPD.

Corrected training maps and frozen training preprocessing are reused on the same 3209 SD-matched held-out games. Observed averages are used only for scoring, not prediction inputs or conditional theta.

| Model | Games | ELPD | 95% predictive coverage | Mean interval width |
|---|---:|---:|---:|---:|
| matched_baseline | 3209 | -3009.4773 | 0.9433 | 2.4074 |
| external_sd | 3209 | -3024.2131 | 0.9436 | 2.4091 |

[Per-game/paired scores and joint grouped PPC](Holdout_3209/) retain real chain indices and unseen named-designer sharing; anonymous effects remain independent. No independent-game inferential SE is claimed.

## Original-s-prior sensitivity (6489 games only)

These are separately labelled training-summary comparisons, not a new baseline or a holdout-driven choice. Monte Carlo variation remains in the saved latent summaries.

| Metric | Value |
|---|---:|
| median_absolute_theta_change | 0.0419 |
| max_absolute_theta_change | 0.8616 |
| rank_spearman | 0.9937 |
| top50_overlap | 42.0000 |

## Limits and storage

Historical SD remains a fixed plug-in of unverified snapshot date. First-listed designer grouping, prior sensitivity, feature-selection caveats, simulation undercoverage and PPC discrepancies remain; no causal designer-ability interpretation is warranted. All holdout comparisons are exploratory after earlier team consultation.
Local-only ignored files include complete chain/RNG checkpoints, inputs, recipes, full latent/likelihood draws and joint holdout predictions. Only explicitly named 500-draw development likelihood shares are eligible binary uploads. Preserve source/execution hashes and source models alongside each output.
The previously delivered M1b_WAIC_6489 directory and historical smoke_record_README.md are retained byte-for-byte as historical records. Their dates, source hashes and chain references describe the earlier execution, not the corrected JAGS fits in this report. Do not substitute that 6489 share for the new matched 6416 shares.
Some evidence paths in those retained historical notes are absent from this fresh worktree. Consult the [historical release](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/tree/9a182fe/outputs/P4) or the owner's preserved local archive; ignored complete posterior files were never repository downloads.
Coordinated six-model comparisons and MH-versus-JAGS appendix updates follow the repository's post-merge process; other owners' fits are not rerun here. Reproduction commands and the corrected-data authority are in ../../docs/RERUN_JAGS.md.
