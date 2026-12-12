# P4: corrected-designer rerun of the original JAGS pipelines

Authority: [RERUN_JAGS.md](RERUN_JAGS.md), main
`9cb34066cc70d5a08115e83eea45151ec352608f`. This run is separate from both
the historical pre-correction posteriors and the corrected independent MH
appendix. It changes the inputs to the original model, not its priors or sampler.

## What was corrected

P1 corrected quoted designer-list parsing. Commas inside names must not split a
single designer; quoted apostrophes must also survive parsing. Reusing old
designer indices would retain the error even with corrected labels. Some
`multi_designer` indicators change too, so both the design matrix and designer
mapping must be rebuilt from the corrected training rows.

[Input audit](../outputs/P4/rerun_audit/data_change_audit.json) compares the
corrected root CSVs with the owner's preserved original inputs. The 6,489
development IDs, 3,244 comparison IDs, row order, outcomes, rating counts and all
non-designer columns are unchanged. Development has 75 changed first names and
24 changed multi-designer flags; comparison has 32 and nine respectively.
The matched 6,416/3,209 cohorts keep their original SD-match rule and order.

## Results and boundaries

- [Current four-fit diagnostics and scale estimates](../outputs/P4/README.md).
- [Matched model comparison](../outputs/P4/ExternalSD_6416/comparison/): main
  baseline versus ExternalSD contrast, with identical training rows and recipes.
- [Exploratory holdout validation](../outputs/P4/Holdout_3209/README.md): observed
  mean-rating predictions, distinct from development likelihood/PPC.
- [Updated figures](../figures/P4/presentation/README.md): corrected-data
  exhibits; historical slide values must not be copied without rechecking.

Four chains retain at least 4,000 draws each after 2,000 adaptation and 2,000
burn-in iterations. All monitored and derived parameters must satisfy R-hat
<=1.01, bulk/tail ESS >=400, and mean MCSE/posterior SD <=0.05. Full chain
checkpoints and genuine chain/retained-row indices are preserved locally.
The 400-game smoke checks implementation; its short-chain diagnostic failure
is retained and never presented as formal convergence.

The 6,489 baseline and upper-6 sensitivity remain separate, supplementary runs.
Do not use the upper-6 sensitivity for the matched comparison or holdout. This
PR does not rerun other members' models or publish new six-model rankings.
Coordinated comparisons and the MH-versus-JAGS appendix follow after merging
both owners' reruns, as specified by the team.

## Reproduction

Use a fresh checkout/worktree of **this delivery commit**, which contains the
new `M1b_corrected_*` helpers. The corrected inputs and original fit engines are
anchored to `9cb34066cc70d5a08115e83eea45151ec352608f`; that older base alone does
not contain the new delivery helpers. Start with empty fitting/prediction output
paths. Preserve previous outputs elsewhere first; the runners reject existing
fits. R packages: `rjags`, `coda`, `posterior`; JAGS with the `glm` module;
Python 3 standard library. This execution used R 4.5.3/JAGS 4.3.2. On Windows,
set `P4_RSCRIPT`, `JAGS_HOME`, and (if needed) `R_LIBS_USER` to your own installed
locations. These paths and the local runtime are not distributed.

Regenerating the corrected numerical results is separate from preserving
historical records. After moving the prior P4 output directory to a backup in
the fresh worktree, restore just the unchanged legacy handoff/smoke records:

```powershell
git restore --source=HEAD --worktree -- outputs/P4/M1b_WAIC_6489 outputs/P4/smoke_record_README.md
```

These paths are archival only; none is a source posterior for the new fits.
Do not restore an old fitting directory into a newly generated result directory.

Run from the repository root. The original wrappers initialize the Windows
UTF-8 locale and limit numerical-library threads. For direct R calls, initialize
the same environment first:

```powershell
. ./code/P4/P4_runtime.ps1
Initialize-P4Environment (Get-Location).Path
$rscript = Get-P4Runtime (Get-Location).Path
py -3 code/tests/test_p1_raw_sources.py
py -3 code/P4/M1b_corrected_input_audit.py
& $rscript --vanilla code/tests/test_historical_source.R .
& $rscript --vanilla code/P4/M1b_checks.R
& $rscript --vanilla code/P4/M1b_sd_checks.R
py -3 code/P4/M1b_sd_provenance.py capture
py -3 code/P4/M1b_corrected_provenance.py capture
./code/P4/run_sd.ps1 -Stage prepare
./code/P4/run_sd.ps1 -Stage smoke
./code/P4/run_sd.ps1 -Stage baseline
./code/P4/run_sd.ps1 -Stage external
./code/P4/run_analysis.ps1 -Stage information
```

Stop on any command failure. Input-change audit and implementation checks must
exist before the next gate. `M1b_corrected_provenance.py` compares core files
with Git HEAD; this delivery leaves those core input/engine blobs unchanged.
The supplied manifest records this execution's actual base and capture timing
(during matched warmup, before 6,489 fits). A fresh reproduction should capture
its own manifest before fitting, following the command order above.

```powershell
./code/P4/M1b_corrected_gate.ps1
./code/P4/run_analysis.ps1 -Stage baseline
./code/P4/run_analysis.ps1 -Stage sensitivity
./code/P4/run_analysis.ps1 -Stage compare
& $rscript --vanilla code/P4/M1b_final_checks.R
& $rscript --vanilla code/P4/M1b_sd_compare.R
& $rscript --vanilla code/P4/M1b_corrected_share_metadata.R
& $rscript --vanilla code/P4/M1b_sd_validate.R
& $rscript --vanilla code/P4/M1b_corrected_checks.R
py -3 code/P4/M1b_sd_provenance.py verify
py -3 code/P4/M1b_corrected_provenance.py verify
```

The original holdout code requires exactly 4,000 draws per chain. If either
matched fit needs longer chains, preserve them and record that outcome in the
PR before deciding how to extend holdout indexing. Do not silently truncate.
For two passing 4,000-draw matched fits:

```powershell
py -3 code/P4/M1b_holdout_integrity.py snapshot
py -3 code/P4/M1b_holdout_provenance.py capture
& $rscript --vanilla code/P4/M1b_holdout_checks.R
./code/P4/run_holdout.ps1 -Stage audit
./code/P4/run_holdout.ps1 -Stage baseline
./code/P4/run_holdout.ps1 -Stage external
& $rscript --vanilla code/P4/M1b_holdout_report.R
& $rscript --vanilla code/P4/M1b_holdout_validate.R
py -3 code/P4/M1b_holdout_provenance.py verify
py -3 code/P4/M1b_holdout_integrity.py verify
py -3 code/P4/M1b_holdout_provenance.py package
& $rscript --vanilla code/P4/M1b_corrected_report.R
& $rscript --vanilla code/P4/M1b_presentation_figures.R
py -3 code/P4/M1b_sd_provenance.py package
py -3 code/P4/M1b_corrected_package.py build
```

Do not use `M1b_sd_report.R` for the corrected run: its historical numerical
prose describes the earlier execution. The corrected report derives numbers
from the new summaries. Inspect the rendered images before publication.

## Storage and interpretation

Uploaded: model copies, scripts, IDs, preprocessing CSVs, designer maps,
diagnostics/progress, memory measurements, source/artifact hashes, comparison
tables, holdout predictions and the explicitly allowed two 500 x 6,416
likelihood RDS shares. Each share selects 125 deterministic, evenly spaced
retained rows per chain and records the real indices. No final WAIC ranking
is computed here.

The shared RDS keeps `train_md5` for the actual fitted working CSV and adds
`train_md5_git_lf` plus both SHA256 values. They differ only by CRLF/LF, verified
against the complete Git blob. P5's current comparison script checks only the
raw MD5; when consuming on an LF checkout, its owner should check the LF field
as well. Other members' source files are not modified here. A portable check is:

```r
stopifnot(unname(tools::md5sum("dev_subsample.csv")) %in%
          c(p4$train_md5, p4$train_md5_git_lf))
```

Local-only ignored: full parameter chains/RNG states, inputs/recipes, full
latent/loglik draws and joint holdout replications. Hash inventories identify
these files as local-only, not downloadable repository links. Regenerate them
with the commands above. CSV summaries alone cannot recreate the joint posterior.

Development likelihood integrates game-level theta and each anonymous game's
independent designer effect, while conditioning on named training designer
effects. Holdout prediction propagates new designer uncertainty and shares an
effect across games of the same unseen named designer. Anonymous games remain
independent. Predictions condition on covariates and current rating counts;
holdout averages are used only for evaluation.

Convergence does not establish model adequacy. Historical SD remains a fixed
plug-in with unverified snapshot date/ignored estimation uncertainty; tau is
constant. Previous simulation undercoverage, PPC mismatches and s-prior
sensitivity remain limitations. Designer effects are conditional associations,
not causal ability rankings. The team's previously explored holdout is not an
untouched final test set.
