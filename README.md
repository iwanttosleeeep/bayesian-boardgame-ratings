# How much should we shrink a board game rating?

STAT6106 Bayesian Data Analysis · Analysis status · 14 December 2026

A game with 30 ratings and a game with 30,000 ratings can have the same observed mean. We estimate how strongly each mean should move toward a population prediction, how uncertainty affects rankings, and which game features are associated with ratings and rating counts.

| Question | Current evidence | Source |
| --- | --- | --- |
| How much shrinkage? | M1a Extended has a median effective shrinkage of **3.02 pseudo-votes** across 21,375 SD-matched games. The constant-weight approximation to BGG's benchmark gives **1,874** at target 5.5. | [M1a handoff](outputs/P5/P6_Full_Handoff/README.md) · [BGG benchmark](outputs/P6/bgg_benchmark_summary.csv) |
| What changes with corrected designer credits? | Among 778.0 training games with 30–40 ratings, the final M1b JAGS fits give median absolute rating adjustments of **0.2152** with Baseline and **0.0699** with historical SD. In the extended original-MALA count-model rerun, the multiple-designer pre-truncation mean ratio is **1.274**, with 95% credible interval **[1.186, 1.373]**. | [Grouped shrinkage](outputs/P4/ExternalSD_6416/comparison/grouped_shrinkage.csv) · [Count-model effects](tables/P3/M2_NB_effects.csv) |
| How do rankings change? | Across 21,375 games, the two top tens have zero overlap and the overall Spearman correlation is about **0.776**. | [P6 results](outputs/P6/README.md) |

## Main analysis and appendix

The root P1 datasets include the corrected designer credits. The team's original pipelines define the main M1b and M2 analysis: JAGS for M1b and the P3 MALA sampler for M2. See the [rerun instructions](docs/RERUN_JAGS.md) for the commands and delivery requirements.

The current P3 posteriors and tables use the corrected-data original-MALA rerun. Following the PR #21 convergence review, Poisson retains its original 4,000 draws, NB was rerun with 12,000 sampling iterations per chain and retains 8,000 draws, and the wide-prior sensitivity fit was extended to 48,000 iterations per chain and 8,000 retained draws after its initial maximum R-hat was 1.01243. See the [P3 rerun record](docs/P3_RERUN_2026-12-11.md). The wide-prior sensitivity fit uses random-walk Metropolis. The final M1b JAGS runs supply both matched P5 rows. The [independent MH cross-check (appendix)](outputs/designer_correction/README.md) compares saved fits from both pipelines.

| Area | Files |
| --- | --- |
| P1 source, cleaning, dictionary and fixed split | [Data guide](docs/P1_DATA_GUIDE.md) · [Raw sources](data/raw/README.md) |
| M0 matched JAGS regression | [Matched M0 results](outputs/P2/Matched_6416/) |
| M2 truncated count models | [P3 handoff](docs/P3_HANDOFF.md) · [Tables](tables/P3/) |
| M1b designer effects and shrinkage | [P4 results](outputs/P4/README.md) · [Comparison with independent MH](outputs/designer_correction/README.md) |
| M1a and predictive comparisons | [P5 results](outputs/P5/README.md) · [Matched WAIC](outputs/P5/WAIC_Comparison_6416/WAIC_six_model_summary.csv) · [Holdout scores and designer strata](outputs/P5/Holdout_Comparison_3209/README.md) |
| Rankings and benchmark | [P6 results](outputs/P6/) · [Ranking figures](figures/P6/) |

The matched rating-model comparison uses 6,416 development games and 3,209 exploratory holdout games. The game-level split allows designers to occur in both sets. M2 models rating counts on 19,440 complete cases. Its WAIC applies only to the count models.

Early exploration (Models A–E) used a random 80/20 split of the full data, so no subset of games is untouched; all predictive comparisons are exploratory.

[M1a constant-τ ablation](outputs/P5/M1a_ConstantTau/README.md) · [M0 prior sensitivity](outputs/P2/Sensitivity_6416/README.md) · [Prior predictive checks](figures/prior_predictive/README.md) · [Matched PSIS-LOO](outputs/P5/WAIC_Comparison_6416/PSIS_LOO_6416.csv)

[Submission builder](scripts/make_submission.sh) · [Change and verification audit](docs/DESIGNER_CORRECTION_AUDIT.md) · [Reproduction instructions](docs/REPRODUCTION.md) · [Reference index](docs/REPOSITORY_REFERENCE_AUDIT.md) · [Pre-correction release](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/tree/9a182fea3f7edaa13c4718eaee9fabe18c4ec4ec) · [1 December presentation as delivered](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/blob/9a182fea3f7edaa13c4718eaee9fabe18c4ec4ec/slides/STAT6106_Presentation.pptx)

The appendix retains the [historical CAVI comparison](archive/M0_variational/code/README.md).
