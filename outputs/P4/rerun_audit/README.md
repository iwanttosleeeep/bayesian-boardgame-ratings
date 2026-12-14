# Corrected-designer JAGS execution evidence

Start with the [four-fit results](../README.md) and
[reproduction instructions](../../../docs/P4_CORRECTED_JAGS_RERUN.md).

- `data_change_audit.json`: historical P4 Git inputs versus corrected data;
  exact IDs/order and all non-designer fields agree.
- `training_data_hashes.csv`: exact working and byte-equivalent Git LF hashes.
  See the reproduction document for P5's portable MD5 check.
- `execution_dependencies.csv`: frozen core fit engines, data and runtime
  wrappers. The actual capture note distinguishes matched warmup from later
  full-development fitting; this manifest was not regenerated after fitting.
- `model_diagnostics.csv`, `scale_summary.csv`: actual new four-chain results.
- `independent_checks.csv`: fresh diagnostics for every monitored/derived
  parameter, exact training recipe/design/map reconstruction and indexed
  likelihood checks. Shared-likelihood checks apply to the two 6,416-game
  shares only; the zero placeholder for a 6,489 run does not mean it had a new
  500-draw shared file. Its full local latent/loglik artifacts are checked in
  `../resources/final_verification.csv`.
- `checker_rowname_resolution.txt`: transparent record of a supplemental
  checker row-dimname false failure and its strict regression check. No fit was
  restarted, altered or discarded.
- `original_posterior_protection.txt`: the owner's original 103 local RDS
  artifacts and historical repository handoff records remain unchanged.
- `delivery_sources.csv`, `delivery_artifacts.csv`: final source/artifact
  hashes, sizes and uploaded-versus-local storage policy. The artifact registry
  excludes itself; text uploaded to Git is hashed after LF normalization.

Old MH/historical-schema `parameters.csv`, `summary.csv`, `inputs.json`,
`waic_pointwise.csv` and duplicate old per-fit holdout exports are not mixed
into these fresh JAGS output directories. Use the new `diagnostics.csv`,
`chain_configuration.csv`, preprocessing CSVs and dedicated `Holdout_3209`
results instead. Prior results remain in Git history, the independent MH
appendix and the preserved owner checkout/local backup. The previously
delivered `M1b_WAIC_6489` and historical smoke note are retained unchanged as
explicitly historical records.

Complete chains/RNG states, inputs/recipes, latent/loglik draws and joint
holdout replications remain local-only. The two new 500 x 6,416 likelihood
shares are the only newly uploaded RDS files; the original 6,489 share is not
recomputed or replaced. No cross-owner fit or final six-model ranking is
regenerated here.
