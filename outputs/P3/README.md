# M2 posterior files

The current P3 posteriors use the original `code/P3/02b_fit_M2_source.R` preconditioned MALA pipeline on corrected designer credits. Following the PR #21 convergence review:

- Poisson retains the original four-chain, 4,000-draw posterior (1,000 per chain); its RDS is unchanged.
- The NB main model was rerun with 12,000 sampling iterations per chain and retains 8,000 draws (2,000 per chain).
- The wide-prior NB sensitivity model was extended from 24,000 to 48,000 iterations per chain after its initial maximum rank-normalized split R-hat was 1.01243, and retains 8,000 draws (2,000 per chain).

The [independent MH cross-check](../designer_correction/README.md#final-pipeline-comparison) compares these saved fits with the December 2 appendix runs. The two main fits record the MALA source and settings in their `run` metadata; the wide-prior fit uses the random-walk Metropolis sensitivity script.

- [Rerun inputs, commands, results and diagnostics](../../docs/P3_RERUN_2026-12-11.md)
- [Validation record](P3_rerun_validation.txt)
- [Count-model tables](../../tables/P3)
- [Count-model figures](../../figures/P3)
- [Reproduction instructions](../../docs/P3_REPRODUCE.md)

The JAGS specifications document the likelihoods and priors but are not the source of these draws. The independent 6,000-draw MH fits remain in the [designer-correction appendix](../designer_correction/README.md) as a cross-check and are not the source of the current P3 tables.

The two full pointwise log-likelihood caches are not committed because each exceeds 100 MB; the NB cache approximately doubled after its chain extension. They are intermediates, not posterior draws, and can be regenerated with `03_analyze_M2.R`.
