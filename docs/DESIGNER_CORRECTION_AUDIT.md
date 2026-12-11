# Designer-credit correction audit

The reference release is [`9a182fe`](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/tree/9a182fea3f7edaa13c4718eaee9fabe18c4ec4ec). Quoted BGG lists now preserve commas, apostrophes and escaped quotation marks within a credit. On 21,631 games, 233 first-listed names changed and 77 false multiple-designer flags were cleared. The matched training and holdout samples contain 24 and 9 corrected flags, and the complete count-model sample contains 72. The release includes a [row-level change ledger](../outputs/designer_correction/corrected_games.csv).

| Quantity | November release | Final |
| --- | ---: | ---: |
| 6,416-game WAIC, M1b Baseline / ExternalSD | 11,766.70 / 11,758.52 | 11,749.36 / 11,756.23 |
| 3,209-game ELPD, M1b Baseline / ExternalSD | −3,009.64 / −3,024.70 | −3,009.75 / −3,024.74 |
| ExternalSD minus Baseline ELPD, approximate cluster 95% interval | −15.06 [−31.40, 1.28] | −14.99 [−31.28, 1.31] |
| 6,489-game M1b development WAIC | 11,939.47 | 11,932.91 |
| M2 negative-binomial / Poisson WAIC | 266,545 / 50,805,323 | 266,541 / 50,785,109 |
| M2 negative-binomial multiple-designer mean ratio | 1.264 [1.174, 1.359] | 1.277 [1.186, 1.375] |

The matched WAIC ordering reverses. Its ExternalSD-minus-Baseline difference is 6.87 with gamewise SE 24.62. Pointwise penalties exceed 0.4 for 844 Baseline games (13.2%) and 926 ExternalSD games (14.4%). Holdout ELPD remains the primary exploratory assessment. Its interval includes zero. The corrected negative-binomial model still overpredicts the median rating count, about 195 against an observed 140. Independent Monte Carlo draws contribute to differences between releases.

## Original-pipeline P3 rerun

The M2 entries above describe the independent MH cross-check. On 11 December, the current P3 outputs were rerun with the original `02b_fit_M2_source.R` preconditioned MALA pipeline on the same corrected root data. The main and wide-prior fits each have four chains and 4,000 retained draws.

| Quantity | Current original-MALA P3 |
| --- | ---: |
| M2 negative-binomial / Poisson WAIC | 266,542.561 / 50,802,777.334 |
| M2 negative-binomial multiple-designer mean ratio | 1.275244 [1.185322, 1.370470] |
| Poisson maximum R-hat / minimum ESS | 1.002209 / 2,428.5 |
| Negative-binomial maximum R-hat / minimum ESS | 1.014686 / 287.5 |
| Wide-prior negative-binomial maximum R-hat / minimum ESS | 1.016774 / 402.7 |

The independent MH fits remain available below as an appendix cross-check. The [P3 rerun record](P3_RERUN_2026-12-11.md) documents the exact commands, input hash, WAIC stability and validation. The substantive model ordering and designer-effect conclusions agree across the two implementations.

## Verification

- Reconciled the original raw checksums, nine shared numeric fields, three designer fields and 40 tag indicators in all three released cohorts. Verified the historical SD joins and regenerated all fit design artifacts from the root data.
- Matched all input manifests and 28 posterior files against SHA-256 records. Recomputed the complete parameter summaries, rank-normalized R-hat, bulk and tail ESS, MCSE, and primary pointwise scores from the saved chains. Across seven fits, maximum R-hat is 1.0061 or lower, minimum bulk ESS is 971 and minimum tail ESS is 467.5 (rounded).
- Compared M1b densities with a separate Gaussian block calculation and M2 truncated pointwise densities with base R on all 19,440 games at one draw from each chain. Verified prior scales, shape/rate conventions, transformations, and support against the model specifications.
- Recomputed matched WAIC, paired holdout ELPD and the 6,489-game supplementary WAIC using aligned game IDs. The original 500-draw conditional WAIC convention is retained for M1b. M2 WAIC uses all 6,000 draws.
- Confirmed the M0 prepared response, standardized and raw design matrices and IDs agree exactly for the old and corrected development tables. M1a uses the same observed means, counts and historical SD. The M0 posteriors, both M1a posterior sets, P6 handoff, ranking files and ranking figures retain their original Git blobs.
- The [dated presentation](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/blob/9a182fea3f7edaa13c4718eaee9fabe18c4ec4ec/slides/STAT6106_Presentation.pptx) records the analysis available on 1 December. Its results and sampling descriptions belong to that release.

[Seven-fit diagnostics](../outputs/designer_correction/model_comparison.csv) · [Effect estimates](../outputs/designer_correction/multi_designer_comparison.csv) · [Reproduction and checks](REPRODUCTION.md)
