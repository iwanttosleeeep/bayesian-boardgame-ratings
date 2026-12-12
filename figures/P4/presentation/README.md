# P4 figures: corrected-designer JAGS fits

Both figures use the newly rerun **original JAGS** matched baseline and
M1b-ExternalSD on the same **6,416 development games**. They do not use the
6,489-game fit, upper-6 sensitivity, historical PR #5 posterior or independent
MH appendix. Colours follow the P6 palette: blue = baseline, orange = ExternalSD.

| Theme | PNG preview | Vector PDF | Exact plotted data |
|---|---|---|---|
| Score adjustment by rating count | [PNG](fig1_shrinkage_by_rating_count.png) | [PDF](fig1_shrinkage_by_rating_count.pdf) | [CSV](shrinkage_plot_data.csv) |
| Designer effects and uncertainty | [PNG](fig2_designer_effects.png) | [PDF](fig2_designer_effects.pdf) | [CSV](designer_plot_data.csv) |

Figure 1 points are median absolute changes from observed mean to posterior
latent-rating mean; bars are across-game interquartile ranges, **not** posterior
credible intervals. Count bands partition all 6,416 games; x positions are
within-band median counts on a logarithmic axis. Smaller adjustment does not
establish better prediction.

Figure 2 selects the 14 named designers with the most training games, using
name order to resolve ties. Both models use the same selected designers.
Intervals are saved 95% posterior credible intervals, not intervals inferred
from mean effects. These are conditional associations after controlling for
game features, not causal ability rankings. Selection is not by effect size.

The figures are development summaries, not holdout performance. Rounded values
in older slides should be checked against these CSVs before reuse.

- [Renderer](../../../code/P4/M1b_presentation_figures.R); no fitting or scoring.
- [Rendering/data checks](validation.txt).
- [Corrected JAGS diagnostics and estimates](../../../outputs/P4/README.md).
- [Reproduction](../../../docs/P4_CORRECTED_JAGS_RERUN.md).
- [Separate independent MH appendix](../../../outputs/designer_correction/README.md).
