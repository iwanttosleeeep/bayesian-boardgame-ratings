# Reproduce the final analysis

Run commands at the checkout root. The published posterior files are sufficient for all reporting. Python requires numpy, scipy, pandas, matplotlib and threadpoolctl. R requires the posterior package for convergence checks. Version details and model-specific inputs are recorded in the [fit archive](../outputs/designer_correction/README.md).

```sh
python3 code/tests/test_p1_raw_sources.py
Rscript code/tests/test_historical_source.R
python3 code/refit/verify_release.py
sh code/refit/publish.sh
python3 code/tests/check_final_release.py
```

Verification reads the saved draws. Publication exports the RDS likelihood and posterior handoffs, tables and analytical figures from those draws. The P5 comparisons use fixed game ordering, cluster definitions and scoring conventions. P1 scripts 01–04 rebuild the cleaned development and holdout files from the pinned raw inputs as described in the [data guide](P1_DATA_GUIDE.md).

For independent computational reproduction of sampling, [run.sh](../code/refit/run.sh) prepares a separate output directory by default. Fitting is optional. The M2 proposal calibration files preserve the exact pre-correction tuning used for the accepted run. M1b uses grouped marginal Gaussian likelihoods and exact conditional random effects. M2 uses normalized left-truncated count likelihoods. All seven use independent-proposal Metropolis–Hastings.

Unchanged model workflows remain in [P2](../code/P2/README.md), [P5](../outputs/P5/README.md) and [P6](../outputs/P6/README.md). The [previous release](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/tree/9a182fea3f7edaa13c4718eaee9fabe18c4ec4ec) retains its own model caches, methods, original tables and presentation.
