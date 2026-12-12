"""Supplement original execution manifests; no posterior reuse or modifications."""
from pathlib import Path
import csv, hashlib, subprocess, sys
root=Path("outputs/P4/rerun_audit")
root.mkdir(parents=True,exist_ok=True)
paths=[Path("code/P4")/p for p in ("M1b_prepare.R","M1b_diagnostics.R","M1b_baseline.bug",
       "M1b_sd_inference.R","M1b_sd_run.R","M1b_inference.R","M1b_analysis.R",
       "P4_runtime.ps1","run_sd.ps1","run_analysis.ps1")]
paths += [Path("dev_subsample.csv"),Path("comparison_sample.csv"),
          Path("outputs/P5/M1a_Extended_ExternalSD/P5_SD_matched.csv")]
manifest=root/"execution_dependencies.csv"
sha=lambda b:hashlib.sha256(b).hexdigest()
mode=sys.argv[1] if len(sys.argv)>1 else "verify"
if mode=="capture":
    if manifest.exists():raise SystemExit("Existing execution dependency manifest preserved")
    commit=subprocess.check_output(["git","rev-parse","HEAD"],text=True).strip()
    with manifest.open("w",newline="",encoding="utf-8") as f:
        w=csv.writer(f);w.writerow(["path","bytes","sha256","base_commit","capture_note"])
        for p in paths:
            actual=p.read_bytes()
            committed=subprocess.check_output(["git","show",f"HEAD:{p.as_posix()}"])
            assert actual.replace(b"\r\n",b"\n")==committed.replace(b"\r\n",b"\n"),p
            w.writerow([p.as_posix(),len(actual),sha(actual),commit,
                "core source/data matched checked-out Git HEAD at capture; execution stage must be recorded separately"])
elif mode=="verify":
    with manifest.open(encoding="utf-8") as f:
        for r in csv.DictReader(f):
            actual=Path(r["path"]).read_bytes()
            assert len(actual)==int(r["bytes"]) and sha(actual)==r["sha256"],r["path"]
else:raise SystemExit("Specify capture or verify")
print("PASS: supplemental corrected execution dependencies",mode)
