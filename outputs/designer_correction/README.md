# Corrected designer credits and posterior fits · 2 December 2026

[Changed games](corrected_games.csv) lists the previous and corrected first credit and multiple-credit flag, keyed by game ID, against release `9a182fe`. Of 21,631 games, 233 have a corrected first credit, and 77 of those change from multiple designers to a single designer. The released development and holdout tables contain 75 and 32 corrected names and 24 and 9 corrected flags respectively. The 19,440-game count-model sample contains 72 corrected flags. The row order, sample membership, outcomes and 40 category/mechanic indicators agree with the preceding release. The four root CSVs and [data guide](../../docs/P1_DATA_GUIDE.md) describe the correction. The full CSV here is a snapshot of the data used for this run.

## Final pipeline comparison

The December 2 independent MH chains and their outputs below are the preserved cross-check. The current comparison uses the final P4 JAGS fits, the P3 preconditioned MALA main fits and the P3 random-walk Metropolis wide-prior sensitivity fit.

- [Seven-fit diagnostics and available WAIC](final_vs_mh_models.csv)
- [Population coefficients, scale parameters and 95% posterior intervals](final_vs_mh_parameters.csv)
- [Matched holdout ELPD and coverage, overall and by designer group](final_vs_mh_holdout.csv)
- [Matched shrinkage by rating count](final_vs_mh_shrinkage.csv)

The P5 script [18_Compare_Final_And_MH.py](../../code/P5/18_Compare_Final_And_MH.py) rebuilds these tables from saved results. Designer maps are compared by name because fitted integer indices can vary with sorting. P3 coefficients use the log pre-truncation mean scale. P3 WAIC uses the draw counts reported for each fit, and Poisson WAIC is sensitive to extreme observations. Matched M1b WAIC uses 500 draws per fit. The holdout uses 16,000 final JAGS draws and 6,000 MH draws. MH coverage is calculated from the saved predictive CDF. The old MH holdout export omits interval widths. The supplementary fits lack a paired final-versus-MH WAIC export.

## December 2 MH outputs

- [Model diagnostics and scores](model_comparison.csv) covers all seven fits. Each model directory contains four chain files, its input fingerprints, parameter summaries with equal-tailed 95% credible intervals, and convergence diagnostics. The `u[j]` rows map to [matched](M1b_designers.csv) or [full-development](M1b_full_designers.csv) designer indices.
- [Matched M1b shrinkage by rating count](grouped_shrinkage.csv) gives the median absolute adjustment and mean weight on the observed average. Each M1b directory also includes per-game latent ratings. Conditional means and weights average over all 6,000 draws, and the interval endpoints use 500 balanced joint draws of the latent ratings.
- [Multiple-designer effect before and after correction](multi_designer_comparison.csv) compares matched M1b coefficients in rating points and M2 exponentiated coefficients on the pre-truncation mean scale.
- [Exploratory holdout scores](holdout_comparison.csv) and [paired ELPD differences](holdout_pairs.csv) use the same 3,209 game IDs. M1a scores are the original fixed predictions. The paired differences use 2,226 clusters with named games grouped by designer and anonymous games each forming their own cluster. Predictions condition on known designer effects for 1,793 games from 902 training designers. The two M1b fits have per-game scores and group-wise posterior predictive checks in their model directories.
- [Poisson predictive checks](M2_Poisson/count_ppc.csv) and [negative-binomial predictive checks](M2_NB/count_ppc.csv) compare the observed counts with 200 replicated datasets drawn under the same lower threshold of 30 ratings.
- Matched M1b baseline has a holdout ELPD of −3,009.75 and external SD has −3,024.74. The external-minus-baseline difference is −14.99 with a designer-cluster approximate 95% interval of [−31.28, 1.31]. The corresponding difference in the preceding release was −15.06. The two versions' development WAIC ordering flips across releases. Pointwise WAIC variance exceeds 0.4 for 13.2% and 14.4% of games. The holdout was used during earlier exploration.
- The M2 negative-binomial WAIC is 266,541 versus 50,785,109 for Poisson. About 52% of Poisson observations trigger the pointwise WAIC warning. The count and rating models have different outcomes.
- In the 6,489-game baseline sensitivity analysis, the posterior mean of the shared rating SD moves from 2.98 to 4.03 when its prior upper bound moves from 3 to 6. The wider-prior M2 negative-binomial fit has maximum rank-normalized split R-hat 1.006 and minimum tail ESS 468.

| Model directory | Training games | Specification |
| --- | ---: | --- |
| [M1b_baseline](M1b_baseline/) | 6,416 | Matched development, shared rating SD with prior upper bound 3 |
| [M1b_external](M1b_external/) | 6,416 | Matched development, fixed historical per-game rating SD |
| [M1b_full_baseline](M1b_full_baseline/) | 6,489 | Full development, shared rating SD with prior upper bound 3 |
| [M1b_full_upper6](M1b_full_upper6/) | 6,489 | Full development, shared rating SD with prior upper bound 6 |
| [M2_Poisson](M2_Poisson/) | 19,440 | Left-truncated Poisson |
| [M2_NB](M2_NB/) | 19,440 | Left-truncated negative binomial |
| [M2_NB_wide](M2_NB_wide/) | 19,440 | Left-truncated negative binomial with wider priors |

## Reproducing the fits

Install the R package `posterior` and the Python packages `numpy`, `scipy`, `pandas` and `threadpoolctl` in the active environments. Run the following from the checkout root. The driver prepares a sibling output directory by default. Set `STAT6106_REFIT_DIR` to choose another destination. Within an existing run it validates each model's input hashes before reusing its sampling checkpoints.

```sh
python3 code/tests/test_p1_raw_sources.py
sh code/refit/run.sh
```

This run used R 4.5.3 with the posterior package 1.8.1, Python 3.14.6, NumPy 2.5.3, SciPy 1.18.1, pandas 3.0.6 and threadpoolctl 3.7.0. [Preparation](../../code/refit/prepare.R) uses the project’s original design functions. [Sampling](../../code/refit/fit.py) uses independent-proposal Metropolis–Hastings with the original likelihoods and priors. It integrates the Gaussian M1b designer intercepts during MH and samples them from their exact conditional distribution at each retained iteration. For M2 the historical posterior summaries initialize and scale the proposal. All reported draws come from new simulations targeting the corrected data. Each model ran four independently seeded chains with 500 discarded transitions per chain, followed by 4,500 transitions and retention of every third draw. The model files store the seeds and acceptance counts.

[Validation and scoring](../../code/refit/summarize.py) checks the M1b log target against a separate Gaussian block calculation and each M2 pointwise likelihood against base R on all 19,440 games at one draw from every chain. R computes rank-normalized R-hat, bulk/tail ESS and MCSE. Holdout density uses all 6,000 new M1b draws. M1b WAIC uses 500 regularly spaced draws to match the historical protocol and conditions on named designer effects. M2 WAIC uses all 6,000 draws. The [comparison script](../../code/refit/compare.py) uses 200 balanced draws for replicated-data checks. M1b holdout interval coverage uses the predictive CDF at the observed average, integrating over all 6,000 draws. The original release used different Monte Carlo draws, so small changes in estimates combine the data correction and sampling variation.
