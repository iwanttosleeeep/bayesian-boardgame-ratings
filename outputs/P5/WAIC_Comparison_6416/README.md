# Matched development WAIC

All six models use 500 draws on 6,416 games. M1b Baseline has the lowest numerical WAIC. The ExternalSD-minus-Baseline difference is 6.87 (gamewise SE 24.62). Conditional scoring produces substantial pointwise reliability warnings.

- [Six models](WAIC_six_model_summary.csv)
- [Paired differences](WAIC_six_model_pairwise.csv)
- [Gamewise diagnostics](WAIC_six_model_gamewise.csv)
- [PSIS-LOO for M0 and the three M1a variants](PSIS_LOO_6416.csv)
- [Seven corrected fits and sampling details](../../designer_correction/README.md)
- [Reproduction instructions](../../../docs/REPRODUCTION.md)

Run script 13 with the `--loo` flag and the R package `loo` to compute PSIS-LOO from the same 500 pointwise draws per model, using chain-aware relative efficiency.
