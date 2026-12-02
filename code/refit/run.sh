#!/bin/sh
# Run from the repository root with Rscript and Python's scientific libraries available.
set -eu
: "${STAT6106_REFIT_DIR:=outputs/designer_correction_reproduced}"
export STAT6106_REFIT_DIR
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
Rscript -e 'if (!requireNamespace("posterior", quietly=TRUE)) stop("Install the R package posterior or set R_LIBS to its library.")'
python3 -c 'import numpy, scipy, pandas, threadpoolctl'
if [ ! -f "$STAT6106_REFIT_DIR/outputs/P3/M2_design.rds" ]; then
  Rscript code/refit/prepare.R "$STAT6106_REFIT_DIR"
fi
for model in M1b_baseline M1b_external M2_Poisson M2_NB M1b_full_baseline M1b_full_upper6 M2_NB_wide; do
  python3 code/refit/fit.py "$model"
  python3 code/refit/summarize.py "$model"
done
python3 code/refit/compare.py
python3 code/refit/latent.py
