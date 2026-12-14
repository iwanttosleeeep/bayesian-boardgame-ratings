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

# The current P3 delivery uses the original MALA rerun, not the independent MH appendix.
count=table("tables/P3/M2_WAIC.csv").set_index("model")
expected_draws={"Poisson":4000,"NB":8000}
assert set(count.index)==set(expected_draws)
assert count.posterior_draws.to_dict()==expected_draws
stability=table("tables/P3/M2_WAIC_stability.csv").set_index("model")
compare(stability.loc[count.index,"waic_full_draws"],count.waic)
compare(stability.loc[count.index,"p_waic_full_draws"],count.p_waic)
compare(stability.loc[count.index,"posterior_draws"],count.posterior_draws)
difference=table("tables/P3/M2_WAIC_difference.csv").iloc[0]
compare(difference.delta_waic,count.loc["NB","waic"]-count.loc["Poisson","waic"])
model_data=pd.read_csv(root/"outputs/P3/M2_model_data.csv",usecols=["id","users_rated"])
assert len(model_data)==19440 and model_data.id.is_unique
r_check=r'''a<-commandArgs(TRUE); root<-a[1]
source(file.path(root,"code/P3/posterior_diagnostics.R"))
stopifnot(is.function(posterior_diagnostics))
expected<-c(Poisson=1000L,NB=2000L,NB_wide=2000L)
for (model in c("Poisson","NB","NB_wide")) {
    p<-readRDS(file.path(root,"outputs/P3",paste0("M2_",model,"_posterior.rds")))
    n_saved<-expected[[model]]
    stopifnot(nrow(p$draws)==4L*n_saved,identical(p$chain,rep(1:4,each=n_saved)),
              all(is.finite(p$draws)))
    if (model!="NB_wide") {
        stopifnot(p$run$implementation=="Preconditioned MALA",
                  p$run$source_script=="code/P3/02b_fit_M2_source.R")
    }
    if (model=="Poisson") stopifnot(p$run$n_iter_per_chain==6000L)
    if (model=="NB") stopifnot(p$run$n_iter_per_chain==12000L)
    s<-read.csv(file.path(root,"tables/P3",paste0("M2_",model,"_posterior_summary.csv")),
                check.names=FALSE)
    stopifnot(identical(s$parameter,colnames(p$draws)))
    expected_summary<-list(posterior_mean=colMeans(p$draws),
                   posterior_sd=apply(p$draws,2,sd),
                   q025=apply(p$draws,2,quantile,.025),
                   median=apply(p$draws,2,median),
                   q975=apply(p$draws,2,quantile,.975))
    for (name in names(expected_summary)) {
        stopifnot(isTRUE(all.equal(s[[name]],unname(expected_summary[[name]]),
                                  tolerance=1e-10,check.attributes=FALSE)))
    }
    conv<-read.csv(file.path(root,"tables/P3",paste0("M2_",model,"_convergence.csv")))
    idx<-match(s$parameter,conv$parameter)
    stopifnot(!anyNA(idx),isTRUE(all.equal(s$rhat,conv$rhat[idx],tolerance=1e-10)),
              isTRUE(all.equal(s$ess,conv$ess[idx],tolerance=1e-10)),
              isTRUE(all.equal(s$bulk_ess,conv$bulk_ess[idx],tolerance=1e-10)),
              isTRUE(all.equal(s$tail_ess,conv$tail_ess[idx],tolerance=1e-10)),
              isTRUE(all.equal(s$mcse_mean,conv$mcse_mean[idx],tolerance=1e-10)),
              all(c("mcse_sd") %in% names(conv)),
              all(is.finite(conv$rhat)),all(is.finite(conv$bulk_ess)),
              all(is.finite(conv$tail_ess)),all(is.finite(conv$mcse_mean)))
}
cat("PASS: current P3 MALA posterior structures, summaries and posterior diagnostics\n")'''
with tempfile.TemporaryDirectory() as tmp:
    script=Path(tmp)/"check_saved.R"
    script.write_text(r_check,encoding="utf-8")
    subprocess.run(["Rscript",str(script),str(root)],check=True)

report=root/"report/sections/P3_M2_popularity.md"
if report.exists():
    text=report.read_text(encoding="utf-8")
    assert "8,000" in text and "4,000" in text
    assert "pre-truncation mean parameter" in text

for p in [root/x for x in git("ls-files","--cached","--others","--exclude-standard","*.md").splitlines()]:
    if not p.exists() or (p.parent==root/"slides" and p.name!="README.md"):continue
    for dest in re.findall(r'\]\(([^)\n]*?)\)',p.read_text()):
        if "://" in dest or dest.startswith(("#","mailto:")):continue
        target=unquote(dest.split("#")[0].strip("<>"))
        assert (p.parent/target).exists(),(p.relative_to(root),target)
print("PASS: corrected datasets, protected result blobs, current P3 MALA and P4/P5 agreement, and local Markdown targets")
