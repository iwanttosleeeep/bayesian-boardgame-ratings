# M0 matched JAGS regression

Run from the checkout root with JAGS, rjags and coda installed.

```sh
Rscript code/P2/M0_run.R --matched-smoke
Rscript code/P2/M0_run.R --matched
Rscript code/P5/13_Compare_Four_Models_WAIC_6416.R
Rscript code/P5/14_Compare_Four_Models_Holdout_3209.R
```

The matched run uses the existing Normal–inverse-Gamma M0 specification. It fits the development covariate imputation and standardization on the ordered 6,416 training games and reuses those statistics for the ordered 3,209 held-out games. The WAIC script computes pointwise log likelihoods from 125 regularly spaced draws per chain. Holdout ELPD and the empirical 95% predictive intervals use 250 regularly spaced draws per chain.

- [Matched results and convergence](../../outputs/P2/Matched_6416/)
- [Matched JAGS and Gibbs validation](../../outputs/P2/Matched_6416/appendix/jags_vs_gibbs.csv)
- [Five-model WAIC](../../outputs/P5/WAIC_Comparison_6416/WAIC_five_model_summary.csv)
- [Five-model holdout ELPD and coverage](../../outputs/P5/Holdout_Comparison_3209/holdout_five_model_summary.csv)

The default runner still reproduces the historical 6,489-game M0 fit.
