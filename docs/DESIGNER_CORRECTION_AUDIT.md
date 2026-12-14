# Designer-credit correction audit

The reference release is [`9a182fe`](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/tree/9a182fea3f7edaa13c4718eaee9fabe18c4ec4ec). Quoted BGG lists now preserve commas, apostrophes and escaped quotation marks within a credit. On 21,631 games, 233 first-listed names changed and 77 false multiple-designer flags were cleared. The matched training and holdout samples contain 24 and 9 corrected flags, and the complete count-model sample contains 72. The release includes a [row-level change ledger](../outputs/designer_correction/corrected_games.csv).

The table records the November release and December 2 MH cross-check. The final analyses are indexed in [P5](../outputs/P5/README.md) and [P3](../outputs/P3/README.md). The [final-versus-MH appendix](../outputs/designer_correction/README.md#final-pipeline-comparison) compares the saved corrected-data runs.

| Quantity | November release | Independent MH cross-check |
| --- | ---: | ---: |
| 6,416-game WAIC, M1b Baseline / ExternalSD | 11,766.70 / 11,758.52 | 11,749.36 / 11,756.23 |
| 3,209-game ELPD, M1b Baseline / ExternalSD | −3,009.64 / −3,024.70 | −3,009.75 / −3,024.74 |
| ExternalSD minus Baseline ELPD, approximate cluster 95% interval | −15.06 [−31.40, 1.28] | −14.99 [−31.28, 1.31] |
| 6,489-game M1b development WAIC | 11,939.47 | 11,932.91 |
| M2 negative-binomial / Poisson WAIC | 266,545 / 50,805,323 | 266,541 / 50,785,109 |
| M2 negative-binomial multiple-designer pre-truncation mean ratio | 1.264 [1.174, 1.359] | 1.277 [1.186, 1.375] |

Between those two historical releases, the matched WAIC ordering reverses. Its ExternalSD-minus-Baseline difference is 6.87 with gamewise SE 24.62. Pointwise penalties exceed 0.4 for 844 Baseline games (13.2%) and 926 ExternalSD games (14.4%). Holdout ELPD remains the primary exploratory assessment. Its interval includes zero. The corrected negative-binomial model still overpredicts the median rating count, about 195 against an observed 140. Independent Monte Carlo draws contribute to differences between releases.

## Original-pipeline P3 rerun

The M2 entries above describe the independent MH cross-check. The current P3 outputs use the original `02b_fit_M2_source.R` preconditioned MALA pipeline on the same corrected root data. Following the PR #21 convergence review, the Poisson posterior remains unchanged at 4,000 draws, the NB main fit retains 8,000 draws, and the wide-prior random-walk Metropolis sensitivity fit also retains 8,000 draws after a diagnostics-driven extension.

| Quantity | Final P3 |
| --- | ---: |
| M2 negative-binomial WAIC, 8,000 draws | 266,541.342 |
| M2 Poisson WAIC, unchanged 4,000 draws | 50,802,777.334 |
| M2 negative-binomial multiple-designer pre-truncation mean ratio | 1.274351 [1.186071, 1.373179] |
| Poisson maximum R-hat / minimum bulk ESS / minimum tail ESS | 1.001962 / 2,210.5 / 2,501.2 |
| Negative-binomial maximum R-hat / minimum bulk ESS / minimum tail ESS | 1.007264 / 523.6 / 879.0 |
| Wide-prior negative-binomial maximum R-hat / minimum bulk ESS / minimum tail ESS | 1.009933 / 815.9 / 1,253.8 |

The independent MH fits remain available below as an appendix cross-check. The [P3 rerun record](P3_RERUN_2026-12-11.md) documents the exact commands, input hash, enhanced diagnostics, WAIC stability and validation. The substantive model ordering and designer-effect conclusions agree across the two implementations. Exponentiated coefficients are ratios of the pre-truncation mean parameter, not ratios of expected observed counts after truncation.

## Verification

- Reconciled the original raw checksums, nine shared numeric fields, three designer fields and 40 tag indicators in all three released cohorts. Verified the historical SD joins and regenerated all fit design artifacts from the root data.
- Matched all input manifests and 28 posterior files against SHA-256 records. Recomputed the complete parameter summaries, rank-normalized R-hat, bulk and tail ESS, MCSE, and primary pointwise scores from the saved chains. Across seven independent MH fits, maximum R-hat is 1.0061 or lower, minimum bulk ESS is 971 and minimum tail ESS is 467.5 (rounded).
- Compared M1b densities with a separate Gaussian block calculation and M2 truncated pointwise densities with base R on all 19,440 games at one draw from each chain. Verified prior scales, shape/rate conventions, transformations, and support against the model specifications.
- Recomputed matched WAIC, paired holdout ELPD and the 6,489-game supplementary WAIC using aligned game IDs. The original 500-draw conditional WAIC convention is retained for M1b. The independent M2 MH WAIC uses all 6,000 draws; the current original-MALA NB and Poisson WAIC use 8,000 and 4,000 draws respectively.
- Verified the current P3 MALA posterior structures, PPC dimensions, paired WAIC arithmetic, posterior summaries and 400-versus-full-draw WAIC stability. `posterior_diagnostics.R` prefers the `posterior` package and records when local DLL policy requires the equivalent base R implementation; real NB diagnostics were cross-checked against ArviZ.
- Confirmed the M0 prepared response, standardized and raw design matrices and IDs agree exactly for the old and corrected development tables. M1a uses the same observed means, counts and historical SD. The M0 posteriors, both M1a posterior sets, P6 handoff, ranking files and ranking figures retain their original Git blobs.
- The [dated presentation](https://github.com/iwanttosleeeep/bayesian-boardgame-ratings/blob/9a182fea3f7edaa13c4718eaee9fabe18c4ec4ec/slides/STAT6106_Presentation.pptx) records the analysis available on 1 December. Its results and sampling descriptions belong to that release.

[Seven-fit diagnostics](../outputs/designer_correction/model_comparison.csv) · [Effect estimates](../outputs/designer_correction/multi_designer_comparison.csv) · [Reproduction and checks](REPRODUCTION.md)
