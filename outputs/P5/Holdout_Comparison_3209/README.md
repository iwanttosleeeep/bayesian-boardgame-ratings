# Exploratory holdout ELPD

All six models score the same 3,209 games. M0 and each M1a model use 1,000 posterior draws. Each M1b model uses all 16,000 draws from its final corrected P4 JAGS fit. The tables report 95% coverage and mean predictive interval width in rating points.

M1b Baseline has the highest ELPD. ExternalSD minus Baseline is −14.74 (designer-cluster SE 8.26, approximate 95% interval [−30.92, 1.45]). The corresponding differences are −2.43 [−16.06, 11.20] across 1,793 seen-named games and −12.16 [−19.96, −4.35] across 1,105 unseen-named games. Intervals are descriptive and use the designer clusters within each comparison. Anonymous games cluster individually. The group definitions use the 6,416-game training designer map and also distinguish missing from uncredited designers.

- [Six-model ELPD, coverage and width](holdout_six_model_summary.csv)
- [All paired comparisons](holdout_six_model_pairs.csv)
- [Six-model summaries by designer group](holdout_six_model_by_designer.csv)
- [Paired comparisons by designer group](holdout_six_model_pairs_by_designer.csv)
- [Final P4 predictive inputs and grouped PPC](../../P4/Holdout_3209/README.md)
- [Reproduction instructions](../../../docs/REPRODUCTION.md)

The four-model CSVs are subsets of the current comparison. The two archived M1a rows retain their exact historical log-score and coverage protocol. Script 14 reconstructs their interval widths using the same saved draws and simulation seeds.
