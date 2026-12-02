#!/bin/sh
# Rebuild the published analysis from saved draws, at the repository root.
set -eu
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
python3 code/refit/publish.py counts
python3 code/refit/export_predictive_counts.py
Rscript code/P3/03_analyze_M2.R
python3 code/refit/publish.py ratings
python3 code/refit/rating_products.py
Rscript code/P4/M1b_presentation_figures.R
python3 code/refit/rating_sensitivity.py
Rscript code/P5/10_Compare_M0_M1a_M1b_WAIC_6489.R
Rscript code/P5/13_Compare_Four_Models_WAIC_6416.R
Rscript code/P5/14_Compare_Four_Models_Holdout_3209.R
Rscript code/P5/15_Generate_P5_Figures.R --comparisons-only
python3 code/P5/16_fig_measured_sd_vs_s.py
