# Re-run the original JAGS pipelines

Use a fresh worktree of this branch with JAGS, R, rjags, coda, posterior and Python 3. The commands use the corrected root CSVs. Move the existing P3/P4 results and P3 tables out of the worktree before running, so the scripts start with empty output paths.

~~~
git worktree add --detach ../boardgame-jags-run HEAD
cd ../boardgame-jags-run
mkdir ../boardgame-retained-mh
mv outputs/P3 ../boardgame-retained-mh/P3-outputs
mv outputs/P4 ../boardgame-retained-mh/P4-outputs
mv tables/P3 ../boardgame-retained-mh/P3-tables
~~~

In PowerShell use New-Item -ItemType Directory and Move-Item for the corresponding steps. Use new destinations on subsequent runs.

## M1b matched JAGS fits and holdout

Run at the checkout root on macOS or Linux.

~~~sh
python3 code/P4/M1b_sd_provenance.py capture
Rscript code/P4/M1b_sd_run.R prepare
Rscript code/P4/M1b_sd_run.R smoke
Rscript code/P4/M1b_sd_run.R baseline
Rscript code/P4/M1b_sd_run.R external
python3 code/P4/M1b_sd_provenance.py verify

python3 code/P4/M1b_holdout_provenance.py capture
Rscript code/P4/M1b_holdout_checks.R
Rscript code/P4/M1b_holdout_run.R audit
Rscript code/P4/M1b_holdout_run.R baseline
Rscript code/P4/M1b_holdout_run.R external
Rscript code/P4/M1b_holdout_report.R
Rscript code/P4/M1b_holdout_validate.R
~~~

The formal fits start four chains, adapt for 2,000 iterations, discard 2,000 and check convergence in 2,000-draw batches from 4,000 to 12,000 per chain. The original holdout runner and validator require exactly 4,000 retained draws per chain and passing diagnostics. If either fit first passes at a later checkpoint, the holdout pipeline needs a decision about how to use the longer chains.

On Windows, use these original PowerShell entry points for the corresponding stages above. Run the provenance, checks, report and validation commands in the same order.

~~~powershell
.\code\P4\run_sd.ps1 -Stage prepare
.\code\P4\run_sd.ps1 -Stage smoke
.\code\P4\run_sd.ps1 -Stage baseline
.\code\P4\run_sd.ps1 -Stage external

.\code\P4\run_holdout.ps1 -Stage audit
.\code\P4\run_holdout.ps1 -Stage baseline
.\code\P4\run_holdout.ps1 -Stage external
~~~

## M1b grouped shrinkage and model comparisons

The matched export reads the full-development baseline diagnostics. Generate those before the export.

~~~sh
Rscript code/P4/M1b_analysis.R information
Rscript code/P4/M1b_analysis.R baseline
Rscript code/P4/M1b_analysis.R sensitivity
Rscript code/P4/M1b_analysis.R compare
Rscript code/P4/M1b_sd_compare.R
~~~

Windows uses the original PowerShell entries below and the same R command for the matched export.

~~~powershell
.\code\P4\run_analysis.ps1 -Stage information
.\code\P4\run_analysis.ps1 -Stage baseline
.\code\P4\run_analysis.ps1 -Stage sensitivity
.\code\P4\run_analysis.ps1 -Stage compare
Rscript code/P4/M1b_sd_compare.R
~~~

With the matched M0 and ablation analysis present in the worktree, regenerate the six-model tables and paired holdout results using the new JAGS shares. The preserved M1a files supply their scores. Run the matched M0 command only if its outputs are absent.

~~~sh
Rscript code/P2/M0_run.R --matched
Rscript code/P5/17_M1a_ConstantTau.R
Rscript code/P5/13_Compare_Four_Models_WAIC_6416.R
Rscript code/P5/14_Compare_Four_Models_Holdout_3209.R
~~~

## M2 count models and tables

The original M2 posteriors came from `02b_fit_M2_source.R` (preconditioned MALA), not JAGS; see [P3_REPRODUCE.md](P3_REPRODUCE.md). Use it for the rerun. Do not use the JAGS version `02_fit_M2.R`: its smoke test projects roughly 30–40 hours per model.

Following the PR #21 convergence review, only the NB main chain length is increased initially. Keep an existing valid Poisson posterior unchanged; a complete source rerun still uses 6,000 iterations for Poisson and 12,000 for NB. The wide-prior run uses the same random-walk algorithm with 48,000 iterations per chain because its initial 24,000-iteration version had maximum rank-normalized split R-hat 1.01243.

~~~sh
Rscript code/P3/01_prepare_data.R .
Rscript code/P3/02b_fit_M2_source.R . poisson 2000 6000 6 4
Rscript code/P3/02b_fit_M2_source.R . negbin 2000 12000 6 4
Rscript code/P3/03_analyze_M2.R .
Rscript code/P3/04_prior_sensitivity.R .
Rscript code/P3/validate_rerun.R .
Rscript code/P3/05_write_report.R .
~~~

Run them in this order: `04_prior_sensitivity.R` reads the new negative-binomial posterior and fits the wide-prior model. `03_analyze_M2.R` exports the M2 WAIC, DIC, effects and predictive checks and regenerates the figures using all retained draws from each model. `validate_rerun.R` recomputes rank-normalized split R-hat, bulk/tail ESS and MCSE, regenerates the posterior summaries and compares 400 draws with each model's full retained draws. `05_write_report.R` then uses the enhanced diagnostics.

## Delivering the results

1. Work on a new branch (`rerun/p3-m2` or `rerun/p4-m1b`) from the latest `main`.
2. Commit the new `outputs/`, `tables/` and `figures/` files the scripts produce. The P4 `.gitignore` already excludes chain files; do not commit any file over 100 MB.
3. Open a pull request with each fit's maximum R-hat, minimum bulk/tail ESS and MCSE. If an M1b fit only passes convergence after 4,000 draws per chain, say so in the PR before running the holdout step.
4. The six-model tables, grouped shrinkage and the MH-versus-JAGS appendix comparison are regenerated after both reruns are merged.

## Timing and release status

Some links in the restored historical notes point to original evidence paths. Those files can be inspected in [the 9a182fe release](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/tree/9a182fe). Use the corrected checkout for computation.

See the [smoke timings and run status](JAGS_SMOKE_TIMING.md). The corrected MH fits are the [independent MH cross-check (appendix)](../outputs/designer_correction/README.md). The restored P3 and P4 documentation retains the team's historical analysis and results.
