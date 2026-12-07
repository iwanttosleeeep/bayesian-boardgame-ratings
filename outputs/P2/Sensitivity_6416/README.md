# Matched M0 prior sensitivity

The two coefficient-prior variants multiply the conditional SD of every coefficient, including the intercept, by 0.5 or 2. The residual-prior variant keeps the main coefficient prior conditional on σ and uses a scaled inverse-chi prior on residual σ with four degrees of freedom and scale √0.5. This is Gamma(2, 1) on precision in the original JAGS parameterization. The weakly informative variant uses independent Normal priors with mean 6.5 and SD 2 for the intercept and mean 0 and SD 1 for each standardized slope. Its residual SD has a half-normal prior with scale 1. All variants use the original JAGS regression and the same training recipe and held games as the [main matched fit](../Matched_6416/README.md).

~~~sh
Rscript code/P2/M0_sensitivity_6416.R beta_sd_x0.5
Rscript code/P2/M0_sensitivity_6416.R beta_sd_x2
Rscript code/P2/M0_sensitivity_6416.R sigma_scaled_inv_chi
Rscript code/P2/M0_sensitivity_6416.R weakly_informative
Rscript code/P2/M0_sensitivity_6416.R summarize
~~~

- [Prior settings](prior_sensitivity_setup.csv)
- [Coefficient and residual SD means and 95% intervals](prior_sensitivity_parameter_summary.csv)
- [WAIC and holdout ELPD](prior_sensitivity_summary.csv)
- [Convergence by scenario and parameter](prior_sensitivity_convergence.csv)
- [Weak-prior predictive check](../../../figures/prior_predictive/M0_weakly_informative.png)
