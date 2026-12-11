# M2 posterior files

The current P3 posteriors are the 11 December 2026 corrected-data rerun using the original `code/P3/02b_fit_M2_source.R` preconditioned MALA pipeline. Each fit contains four chains and 4,000 retained draws in total (1,000 per chain). The two main fits record the MALA source and settings in their `run` metadata; the wide-prior fit uses the random-walk Metropolis sensitivity script.

- [Rerun inputs, commands, results and diagnostics](../../docs/P3_RERUN_2026-12-11.md)
- [Validation record](P3_rerun_validation.txt)
- [Count-model tables](../../tables/P3)
- [Count-model figures](../../figures/P3)
- [Reproduction instructions](../../docs/P3_REPRODUCE.md)

The JAGS specifications document the likelihoods and priors but are not the source of these draws. The independent 6,000-draw MH fits remain in the [designer-correction appendix](../designer_correction/README.md) as a cross-check and are not the source of the current P3 tables.

The two full pointwise log-likelihood caches are not committed because each exceeds 100 MB. They are intermediates, not posterior draws, and can be regenerated with `03_analyze_M2.R`.
