# Matched development WAIC and PSIS-LOO

All six JAGS models use 500 draws on the same 6,416 games, with 125 regularly spaced draws from each chain. The M1b rows use the final corrected P4 JAGS likelihood shares. M1b ExternalSD has the lowest numerical WAIC. ExternalSD minus Baseline is −11.61 (gamewise SE 24.15).

The M1b development likelihood conditions on learned effects for named designers. Both conditional WAIC and PSIS-LOO can be unstable, and these scores do not measure prediction for a new designer. The Pareto-k counts above 0.7 are 401 for Baseline and 496 for ExternalSD. Use the [aligned exploratory holdout](../Holdout_Comparison_3209/README.md) for the primary predictive comparison.

- [Six-model WAIC](WAIC_six_model_summary.csv)
- [Paired WAIC differences](WAIC_six_model_pairwise.csv)
- [Gamewise diagnostics](WAIC_six_model_gamewise.csv)
- [Six-model PSIS-LOO](PSIS_LOO_6416.csv)
- [Final P4 inputs and sampling details](../../P4/README.md)
- [Reproduction instructions](../../../docs/REPRODUCTION.md)

Run script 13 with `--loo` and the R package `loo`. PSIS-LOO uses the same pointwise log-likelihood and chain-aware relative efficiency. The four-model CSVs are subsets of the same current comparison.
