# Prior predictive checks

Each rating model simulates 200 datasets on the 6,416 matched development games. M2 NB simulates 50 datasets on the 19,440 complete count-model games with the original 30-rating truncation. The empirical CDFs compare pooled prior predictive outcomes with the observed distribution. The horizontal scales keep the broad tails visible, and the [summary CSV](prior_predictive_summary.csv) reports quantiles in the original units.

- [M0](M0.png), [M0 with weakly informative priors](M0_weakly_informative.png), and [M1a Extended](M1a_Extended.png)
- [M1b Baseline](M1b_Baseline.png) and [M1b ExternalSD](M1b_ExternalSD.png)
- [M2 negative binomial](M2_NB.png)

JAGS generates the rating-model outcomes with their outcome nodes unobserved. JAGS generates the M2 parameters using the original prior declarations. The direct JAGS forward count check produced infinite draws, so the committed count results use the existing count predictive script's log-survival inversion for the same truncated distribution. No posterior fits or observed count likelihood enter these checks.

Reproduce from the checkout root with R and JAGS using `Rscript code/common/prior_predictive.R`.
