"""Recreate the published 200 count PPC replicates with the original draw indices and seeds."""
from pathlib import Path
import subprocess
import tempfile
import numpy as np
import pandas as pd
from compare import draws_for_ppc
from fit import ROOT

for name in ("M2_Poisson","M2_NB"):
    before=pd.read_csv(ROOT/name/"count_ppc.csv")
    z=np.vstack([draws_for_ppc(ROOT/name/f"chain_{j}.npz")[0] for j in range(1,5)])
    with tempfile.TemporaryDirectory() as tmp:
        file=Path(tmp)/"parameters.csv"
        np.savetxt(file,z,delimiter=",")
        subprocess.run(["Rscript","code/refit/count_ppc.R",str(ROOT),name,str(file),
                        str(Path("outputs/P3")/(name+"_ppc_replicates.rds"))],check=True)
    pd.testing.assert_frame_equal(before,pd.read_csv(ROOT/name/"count_ppc.csv"))
