# M0 JAGS on the matched cohort

The fit uses four chains, with 2,000 burn-in iterations followed by 10,000 sampling iterations per chain and thinning by five. The recorded input fingerprints and preprocessing recipe are in [inputs.rds](inputs.rds). Both prediction and fitting use imputation, centers and scales estimated from the 6,416 development games.

- [Convergence by parameter](convergence.csv)
- [Ordered training IDs](train_game_ids.csv)
- [3,209 holdout predictions](holdout.csv)
- [Appendix validation against Gibbs](appendix/jags_vs_gibbs.csv)
- [WAIC in ascending order](../../P5/WAIC_Comparison_6416/WAIC_six_model_summary.csv)
- [Holdout ELPD and coverage](../../P5/Holdout_Comparison_3209/holdout_six_model_summary.csv)
- [M0 prior sensitivity](../Sensitivity_6416/README.md)
- [PSIS-LOO](../../P5/WAIC_Comparison_6416/PSIS_LOO_6416.csv)
- [Reproduction commands](../../../code/P2/README.md)
