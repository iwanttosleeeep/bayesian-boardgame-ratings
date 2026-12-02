"""Check final cross-model products, shared input lineage, historical deck and links."""
from pathlib import Path
import re
import subprocess
import tempfile
from urllib.parse import unquote
import numpy as np
import pandas as pd

root=Path(__file__).resolve().parents[2]
base="9a182fea3f7edaa13c4718eaee9fabe18c4ec4ec"
archive=root/"outputs/designer_correction"
def git(*args): return subprocess.check_output(["git","-C",str(root),*args],text=True).strip()
def table(path): return pd.read_csv(root/path)
def compare(a,b): np.testing.assert_allclose(a,b,rtol=1e-11,atol=1e-10)

# Verify actual working files against the immutable release, including untracked changes to protected files.
for directory in ["outputs/P2","outputs/P5/M1a_Baseline","outputs/P5/M1a_Extended_ExternalSD",
                  "outputs/P5/P6_Full_Handoff","outputs/P5/Sensitivity_Analysis","outputs/P6","figures/P6"]:
    for line in git("ls-tree","-r",base,directory).splitlines():
        meta,file=line.split("\t",1)
        # The result index may link the final comparisons.
        if file.endswith(".md"): continue
        assert git("hash-object",file)==meta.split()[-1],file
for f in ("data_clean.csv","dev_subsample.csv","comparison_sample.csv"):
    import io
    orig=pd.read_csv(io.BytesIO(subprocess.check_output(["git","-C",str(root),"show",base+":"+f])),dtype=str,keep_default_na=False)
    current=pd.read_csv(root/f,dtype=str,keep_default_na=False)
    assert current.columns.equals(orig.columns)
    fixed=["designer_first","designer_id","multi_designer"]
    pd.testing.assert_frame_equal(orig.drop(columns=fixed),current.drop(columns=fixed))
    n,flags={"data_clean.csv":(233,77),"dev_subsample.csv":(75,24),"comparison_sample.csv":(32,9)}[f]
    assert list((current[fixed]!=orig[fixed]).sum())==[n,n,flags]

summary=table("outputs/P5/WAIC_Comparison_6416/WAIC_four_model_summary.csv").set_index("model")
pw=table("outputs/P5/WAIC_Comparison_6416/WAIC_gamewise_diagnostics.csv")
hold=table("outputs/P5/Holdout_Comparison_3209/holdout_four_model_summary.csv").set_index("model")
for name,label in (("M1b_baseline","M1b_Baseline"),("M1b_external","M1b_ExternalSD")):
    w=pd.read_csv(archive/name/"waic_pointwise.csv")
    h=pd.read_csv(archive/name/"holdout_pointwise.csv")
    assert pw.id.equals(w.id)
    compare(pw[label+"_pointwise_WAIC"],-2*(w.lppd-w.p_waic))
    compare(summary.loc[label,"WAIC"],-2*(w.lppd-w.p_waic).sum())
    compare(hold.loc[label,"ELPD"],h.log_predictive_density.sum())
    compare(hold.loc[label,"coverage_95"],h.predictive_cdf_at_observed.between(.025,.975).mean())
    assert hold.loc[label,"posterior_draws"]==6000
    tag="matched_baseline" if name.endswith("baseline") else "external_sd"
    predictions=table("outputs/P4/Holdout_3209/"+tag+"/holdout_game_predictions.csv")
    assert predictions.id.equals(h.id)
    compare(predictions.log_predictive_density,h.log_predictive_density)
    for g in ("all","seen_named","unseen_named","missing","uncredited"):
        ppc=table("outputs/P4/Holdout_3209/"+tag+"/holdout_grouped_PPC.csv").set_index("group").loc[g]
        expected=pd.read_csv(archive/name/"holdout_ppc.csv").query("group == @g").set_index("statistic")
        for stat in ("mean","variance"):
            compare(ppc["predictive_"+stat+"_low"],expected.loc[stat,"predictive_q025"])
            compare(ppc["predictive_"+stat+"_high"],expected.loc[stat,"predictive_q975"])
pairs=table("outputs/P5/Holdout_Comparison_3209/holdout_pairwise_differences.csv")
compare(pairs.delta_ELPD_A_minus_B,pd.read_csv(archive/"holdout_pairs.csv").delta_ELPD_A_minus_B)
compare(pairs.SE_cluster_approx,pd.read_csv(archive/"holdout_pairs.csv").cluster_SE)
count=table("tables/P3/M2_WAIC.csv").set_index("model")
for family in ("NB","Poisson"):
    expected=pd.read_csv(archive/("M2_"+family)/"summary.csv").iloc[0]
    compare(count.loc[family,"waic"],expected.waic)
    assert count.loc[family,"posterior_draws"]==6000
# Compare every physical-scale RDS draw with its chain file, preserving chain order.
with tempfile.TemporaryDirectory() as tmp:
    binary = Path(tmp)/"draws"
    export = '''a<-commandArgs(TRUE); p<-readRDS(a[1])
        stopifnot(identical(p$chain,rep(1:4,each=1500L)),p$run$kept_per_chain==1500)
        con<-file(a[2],"wb");writeBin(as.numeric(t(p$draws)),con,endian="little");close(con)'''
    for model in ("M2_Poisson","M2_NB","M2_NB_wide"):
        subprocess.run(["Rscript","-e",export,str(root/"outputs/P3"/(model+"_posterior.rds")),
                        str(binary)],check=True)
        blocks=[]
        for j in range(1,5):
            with np.load(archive/model/f"chain_{j}.npz") as chain:
                blocks.append(chain["draws"])
        draws=np.vstack(blocks)
        if model.startswith("M2_NB"):
            draws[:,-1]=np.exp(draws[:,-1])
        np.testing.assert_array_equal(np.fromfile(binary,dtype="<f8").reshape(draws.shape),draws)
for p in [root/x for x in git("ls-files","--cached","--others","--exclude-standard","*.md").splitlines()]:
    if not p.exists() or (p.parent==root/"slides" and p.name!="README.md"):continue
    for dest in re.findall(r'\]\(([^)\n]*?)\)',p.read_text()):
        if "://" in dest or dest.startswith(("#","mailto:")):continue
        target=unquote(dest.split("#")[0].strip("<>"))
        assert (p.parent/target).exists(),(p.relative_to(root),target)
print("PASS: corrected datasets, protected result blobs, P3/P4/P5 agreement and local Markdown file targets")
