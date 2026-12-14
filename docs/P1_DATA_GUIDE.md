# P1 — Data and sampling guide

**Updated 1 December 2026.** The root CSVs contain the corrected designer credits. The [original P1 notes](P1_PIPELINE_NOTES_2026-11-22.md) are preserved separately.

## Published P1 files

| Root file | Scope | Role |
| --- | --- | --- |
| [`data_clean.csv`](../data_clean.csv) | 21,631 rows × 83 fields | Full joined/cleaned data, engineered covariates; source of truth for covariate models |
| [`variable_dictionary.csv`](../variable_dictionary.csv) | 83 variables | Type, missingness, range, meaning |
| [`dev_subsample.csv`](../dev_subsample.csv) | 6,489 games (30%) | Fixed game-level training/development sample |
| [`comparison_sample.csv`](../comparison_sample.csv) | 3,244 games (15%) | Fixed *holdout*, disjoint from development by game ID |

The original public inputs are now committed unchanged: [details.csv](../data/raw/details.csv) (**21,631 × 23**) and [ratings.csv](../data/raw/ratings.csv) (**21,831 × 10**) from TidyTuesday 2022-01-25, pinned to upstream commit `84c6abbadd5a038b99ca01da5aa377a07c8b46a7`. Their shared ID set contains the same 21,631 games as the processed table. The [source record](../data/raw/README.md) and [provenance manifest](../data/raw/tidytuesday_2022-01-25_manifest.json) contain original URLs, upstream commit/date, byte sizes, MD5/SHA-256 and Git blob hashes. Raw files retain their upstream bytes; intermediate RDS files remain local and uncommitted.

The [read-only input check](../code/tests/test_p1_raw_sources.py) confirms nine unchanged numeric fields across the existing full/development/holdout datasets, including zero differences in `average` and `users_rated`. The same test independently parses the original quoted lists and checks all 40 tag indicators and three designer fields in all three cohorts. The source has 302 invalid publication years.

## P1 scripts and reproduction

| Order | Existing root script | Purpose |
| --- | --- | --- |
| 1 | [`01_data_cleaning.R`](../01_data_cleaning.R) | Read `data/raw/details.csv` and `ratings.csv`; merge and clean; save `data/processed/big_clean.rds` |
| 2 | [`02_feature_engineering.R`](../02_feature_engineering.R) | Add categories, mechanics, designer IDs, standardized and capped predictors; save `big_features.rds` |
| 3 | [`03_sampling.R`](../03_sampling.R) | Fixed random split; exports 3 CSVs to local `output/` |
| 4 | [`04_variable_dictionary.R`](../04_variable_dictionary.R) | Generate `output/variable_dictionary.csv` |

The script headers may mention `script/`, but **the committed R scripts are at the repository root**. In RStudio, set the project root as working directory. Both original raw CSVs are now in `data/raw/`, matching Script 01's existing paths. Run the pipeline from the root in this order:

```bash
Rscript 01_data_cleaning.R
Rscript 02_feature_engineering.R
Rscript 03_sampling.R
Rscript 04_variable_dictionary.R
```

These commands generate intermediate objects under `data/processed/` and files under local `output/`; the copies currently shared on GitHub are at **root**. On 1 December the four scripts were run from the pinned raw inputs using R 4.5.3 on macOS. The released tables preserve the established column names, game order, split and unrelated numeric strings. Cross-platform regeneration can differ in the final digits of four log/standardized columns (observed maximum absolute difference below 4e-13).

The designer-credit correction leaves every input to [Script 05](../code/P1/05_eda.R) unchanged. Its descriptive table and ten EDA figures are preserved. The grouped PPC labels identify the historical Gibbs M0 and JAGS M1a Baseline, each on 6,489 development games. See [PPC notes](P1_PPC_NOTES.md).

## Designer correction

The BGG source stores quoted lists. Splitting on commas broke single credits such as `Larry Harris, Jr.`; deleting quotes also damaged names containing apostrophes. Complete first-listed names were restored for 233 games, and 77 single-designer games had their multiple-credit flag corrected. This leaves 5,740 games with multiple listed credits. Missing credits retain an unknown first name and a zero multiple-credit indicator. The fixed split contains 24 corrected flags in development and nine in the holdout. All 40 released tag indicators retain their original values.

The active P3 and P4 outputs use corrected designer credits. Historical model outputs are available in Git history. Use commit `9a182fe` to reproduce that version, including exporters that verify the full training CSV checksum. Historical source hashes belong to that run. See the final [M1b JAGS](../outputs/P4/README.md) and [M2 count model](../outputs/P3/README.md) results and the [independent MH cross-check](../outputs/designer_correction/README.md).

## Key field decisions

- `yearpublished` outside 1900–2022 → missing, and game age uses the **2022** reference year; `log_game_age = log1p(game_age)`.
- Structural zero-as-unknown values for minimum/maximum players, play time and minimum age → missing.
- The original `average`, `users_rated`, `playingtime` and `maxplayers` values are preserved; separate `playingtime_capped` (600) and `maxplayers_capped` (36) derived columns preserve NAs.
- Twenty category and twenty mechanic dummy features; first-listed designer ID and multi-designer flag; missing and uncredited designers need explicit model handling.
- `z_game_age` is standardized **log age**, not raw age. Continuous standardizations and top-20 tag selection were calculated on the **full cleaned table before the split**, a caveat for strict holdout prediction.
- The raw `year` remains uncleaned; use `yearpublished` for modeling.
- Under the research plan `rank`, `bayes_average`, `owned`, `trading`, `wanting`, `wishing` must **not** be predictors; `bayes_average` is for benchmark comparison.

## Sample definition: important for everyone

In [`03_sampling.R`](../03_sampling.R), **3,244** holdout rows are drawn first, then **6,489** distinct development rows from the remainder. There is **zero game-ID overlap**, but **912 designer labels** appear in both partitions, including missing and uncredited. On the 6,416 / 3,209 matched samples the overlap is 902 named designers (904 labels including those two categories). This does **not** validate performance for entirely unseen designers; P4 needs separate seen-/unseen-designer prediction handling.

`comparison_sample.csv` is **not a trainable comparison sample**. Despite the filename, its current meaning is **holdout**. Do not train on it and then report its accuracy as held out. The [supplementary 6,489-game M0/M1a/M1b comparison](../outputs/P5/WAIC_Comparison_6489/README.md) is complete; the current [6,416-game matched-SD WAIC](../outputs/P5/WAIC_Comparison_6416/README.md) and [3,209-game exploratory holdout](../outputs/P5/Holdout_Comparison_3209/README.md) use their documented aligned samples and predictive targets.

P5's two shrinkage models use the same **6,416** games within development that match usable historical per-game rating SD; their exploratory holdout comparison uses **3,209** matched held-out games. P5's output and posterior draws are in [`outputs/P5`](../outputs/P5/). These development/holdout subsets are separate from the completed [21,375-game ranking handoff](../outputs/P5/P6_Full_Handoff/README.md), which reuses the fitted Extended parameters and conditions on each included game's observed rating. Neither scope is the full/current BGG catalogue.

**P1 analytical delivery is complete:** [Script 05](../code/P1/05_eda.R), [ten EDA figures](../figures/README.md#p1-eda-figures-05_edar-23-nov-2026), [descriptive statistics](../tables/eda_descriptive_summary.csv), [Script 06](../code/P1/06_grouped_ppc_m0_m1a.R), [grouped PPC summary](../tables/ppc_grouped_summary.csv) and [PPC notes](P1_PPC_NOTES.md) are committed. Scripts 05–06 read repository-relative inputs and write to `figures/` and `tables/`. See the [script index](../code/P1/README.md) for their input dependencies and the distinction from the root data-preparation pipeline.
