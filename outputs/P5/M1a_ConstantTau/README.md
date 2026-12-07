# M1a Extended with constant τ

JAGS uses the existing Extended model and fixes the log-τ slope to zero. The conditional mean remains linear in training-centred log rating count, and the observation variance still uses the historical per-game SD squared divided by the rating count. The prior on log τ retains the Extended model's intercept prior.

Run from the project root with JAGS, rjags and coda installed.

~~~sh
Rscript code/P5/17_M1a_ConstantTau.R
Rscript code/P5/13_Compare_Four_Models_WAIC_6416.R --loo
Rscript code/P5/14_Compare_Four_Models_Holdout_3209.R
~~~

Pass `--saved` to script 17 to rescore the saved fit. Script 13 uses 125 regularly spaced draws per chain. The holdout uses 1,000 regularly spaced draws pooled across the concatenated chains, as in the Extended comparison.

- [Convergence](convergence.csv)
- [Posterior draws and training IDs](parameter_draws.rds)
- [Per-game holdout scores and intervals](holdout.csv)
