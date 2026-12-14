"""Check final cross-model products, shared input lineage, historical deck and links."""
from pathlib import Path
import io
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

for f in ("data_clean.csv","dev_subsample.csv","comparison_sample.csv"):
    orig=pd.read_csv(io.BytesIO(subprocess.check_output(["git","-C",str(root),"show",base+":"+f])),dtype=str,keep_default_na=False)
    current=pd.read_csv(root/f,dtype=str,keep_default_na=False)
    assert current.columns.equals(orig.columns)
    fixed=["designer_first","designer_id","multi_designer"]
    pd.testing.assert_frame_equal(orig.drop(columns=fixed),current.drop(columns=fixed))
    n,flags={"data_clean.csv":(233,77),"dev_subsample.csv":(75,24),"comparison_sample.csv":(32,9)}[f]
    assert list((current[fixed]!=orig[fixed]).sum())==[n,n,flags]

# The published model artifacts and the independent appendix remain frozen.
integration_base = "9c96fc6"
protected = ("outputs/P2", "outputs/P3", "outputs/P4", "tables/P3", "outputs/P6", "figures/P6",
             "outputs/P5/M1a_Baseline", "outputs/P5/M1a_Extended_ExternalSD", "outputs/P5/M1a_ConstantTau",
             "outputs/P5/P6_Full_Handoff", "outputs/P5/Sensitivity_Analysis", "outputs/designer_correction",
             "tables/eda_descriptive_summary.csv")
eda_figures = git("ls-files", "figures/eda_*.png").splitlines()
for path in (*protected, *eda_figures):
    for line in git("ls-tree", "-r", integration_base, path).splitlines():
        meta, file = line.split("\t", 1)
        if file.endswith(".md"):
            continue
        assert git("hash-object", file) == meta.split()[-1], file

ppc = table("tables/ppc_grouped_summary.csv")
old_ppc = pd.read_csv(io.StringIO(git("show", integration_base+":tables/ppc_grouped_summary.csv")))
pd.testing.assert_frame_equal(ppc[old_ppc.columns], old_ppc, check_exact=False, atol=1e-11, rtol=0)
assert ppc.groupby("model").model_version.first().to_dict() == {"M0":"M0 Gibbs", "M1a":"M1a Baseline JAGS"}
assert ppc.development_games.eq(6489).all() and ppc.posterior_draws.eq(500).all()

waic_root = "outputs/P5/WAIC_Comparison_6416/"
holdout_root = "outputs/P5/Holdout_Comparison_3209/"
summary = table(waic_root+"WAIC_six_model_summary.csv").set_index("model")
pw = table(waic_root+"WAIC_six_model_gamewise.csv")
hold = table(holdout_root+"holdout_six_model_summary.csv").set_index("model")
pairs = table(holdout_root+"holdout_six_model_pairs.csv")
by_designer = table(holdout_root+"holdout_six_model_by_designer.csv").set_index(["model","designer_group"])
pairs_by_designer = table(holdout_root+"holdout_six_model_pairs_by_designer.csv")
loo = table(waic_root+"PSIS_LOO_6416.csv").set_index("model")
mh_comparison = table("outputs/designer_correction/final_vs_mh_models.csv").set_index("model")
mh_holdout = table("outputs/designer_correction/final_vs_mh_holdout.csv").set_index(["model","designer_group"])
assert len(summary) == len(hold) == len(loo) == 6
assert set(summary.index) == set(hold.index) == set(loo.index)
assert len(pairs) == 15 and len(by_designer) == 24 and len(pairs_by_designer) == 60
assert summary.sampler.eq("JAGS").all() and hold.sampler.eq("JAGS").all()
assert pw.id.is_unique and len(pw) == 6416 and summary.posterior_draws.eq(500).all()
compare(loo.loc[summary.index, "WAIC"], summary.WAIC)
for label in summary.index:
    compare(summary.loc[label, "WAIC"], pw[label+"_pointwise_WAIC"].sum())
    compare(summary.loc[label, "p_waic"], pw[label+"_p_waic"].sum())

unchanged = ["M0", "M1a_Baseline", "M1a_Extended", "M1a_ConstantTau"]
for folder, name, active in (
    (waic_root, "WAIC_six_model_summary.csv", summary.drop(columns="delta_WAIC")),
    (waic_root, "PSIS_LOO_6416.csv", loo),
    (holdout_root, "holdout_six_model_summary.csv", hold),
):
    old = pd.read_csv(io.StringIO(git("show",integration_base+":"+folder+name))).set_index("model")
    cols = active.columns.intersection(old.columns)
    pd.testing.assert_frame_equal(active.loc[unchanged,cols],old.loc[unchanged,cols],check_exact=False)

predictions = {}
for name, label, tag in (
    ("M1b_baseline", "M1b_Baseline", "matched_baseline"),
    ("M1b_external", "M1b_ExternalSD", "external_sd"),
):
    mh_waic = pd.read_csv(archive/name/"waic_pointwise.csv")
    mh_pred = pd.read_csv(archive/name/"holdout_pointwise.csv")
    p = table("outputs/P4/Holdout_3209/"+tag+"/holdout_game_predictions.csv")
    predictions[label] = p
    assert p.id.equals(mh_pred.id) and p.id.is_unique
    assert p.designer_group.equals(mh_pred.group) and pw.id.equals(mh_waic.id)
    assert hold.loc[label,"posterior_draws"] == 16000
    compare(mh_comparison.loc[name,"waic_mh"],-2*(mh_waic.lppd-mh_waic.p_waic).sum())
    compare(mh_comparison.loc[name,"waic_final"],summary.loc[label,"WAIC"])
    for group in ("all","seen_named","unseen_named","missing","uncredited"):
        pp = p if group == "all" else p[p.designer_group == group]
        h = hold.loc[label] if group == "all" else by_designer.loc[(label,group)]
        compare(h[["games","ELPD","coverage_95","mean_interval_width"]].to_numpy(dtype=float),
                [len(pp),pp.log_predictive_density.sum(),pp.covered_95.mean(),pp.interval_width.mean()])
        m = mh_pred if group == "all" else mh_pred[mh_pred.group == group]
        mh_h = mh_holdout.loc[(name,group)]
        compare(mh_h.ELPD_final,h.ELPD)
        compare(mh_h.ELPD_mh,m.log_predictive_density.sum())
        compare(mh_h.coverage_95_mh,m.predictive_cdf_at_observed.between(.025,.975).mean())
    assert loo.loc[label,"pareto_k_gt_0_7"] > 0

a = predictions["M1b_ExternalSD"]
b = predictions["M1b_Baseline"]
pd.testing.assert_frame_equal(a[["id","designer_name","designer_group"]],b[["id","designer_name","designer_group"]])
keys = ["M1b_ExternalSD","M1b_Baseline"]
for group in ("all","seen_named","unseen_named","missing","uncredited"):
    subset = a if group == "all" else a[a.designer_group == group]
    cluster = np.where(subset.designer_group.isin(["seen_named","unseen_named"]),
                       subset.designer_group + ":" + subset.designer_name.str.strip(),
                       "anon:" + subset.id.astype(str))
    delta = subset.log_predictive_density - b.loc[subset.index,"log_predictive_density"]
    centered = (delta-delta.mean()).groupby(cluster).sum()
    size = len(centered)
    se = np.sqrt(size/(size-1)*np.square(centered).sum())
    tab = pairs if group == "all" else pairs_by_designer[pairs_by_designer.designer_group == group]
    result = tab.set_index(["model_A","model_B"]).loc[tuple(keys)]
    compare(result[["delta_ELPD_A_minus_B","SE_cluster_approx","approx95_lower","approx95_upper","clusters"]]
            .to_numpy(dtype=float),[delta.sum(),se,delta.sum()-1.96*se,delta.sum()+1.96*se,size])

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
    if (model=="NB_wide") stopifnot(p$run$engine=="Random-walk Metropolis",p$run$n_iter_per_chain==48000L)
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
p4<-file.path(root,"outputs/P4/ExternalSD_6416")
p5<-file.path(root,"outputs/P5/WAIC_Comparison_6416")
pointwise<-read.csv(file.path(p5,"WAIC_six_model_gamewise.csv"))
score<-read.csv(file.path(p5,"WAIC_six_model_summary.csv"))
development<-file.path(root,"dev_subsample.csv")
hash<-unname(tools::md5sum(development))
for (mode in c("matched_baseline","external_sd")) {
    p<-readRDS(file.path(p4,mode,"pointwise_loglik_share.rds"))
    label<-if (mode=="matched_baseline") "M1b_Baseline" else "M1b_ExternalSD"
    expected<-expand.grid(iteration=as.integer(round(seq(1,4000,length.out=125))),chain=1:4)
    stopifnot(p$sampler=="JAGS",p$provenance$model_label==mode,
              hash %in% c(p$train_md5,p$train_md5_git_lf),p$train_md5!=p$train_md5_git_lf,
              identical(as.integer(p$ids),pointwise$id),identical(dim(p$loglik),c(500L,6416L)),
              identical(p$draw_index$chain,expected$chain),
              identical(p$draw_index$iteration,expected$iteration),
              all(is.finite(p$loglik)))
    lppd<-apply(p$loglik,2,function(x) max(x)+log(mean(exp(x-max(x)))))
    penalty<-apply(p$loglik,2,var)
    stopifnot(isTRUE(all.equal(unname(-2*(lppd-penalty)),pointwise[[paste0(label,"_pointwise_WAIC")]])),
              isTRUE(all.equal(unname(penalty),pointwise[[paste0(label,"_p_waic")]])),
              sum(penalty>0.4)==score$n_pointwise_p_waic_gt_0_4[score$model==label])
}
cat("PASS: current P3 posterior, diagnostics and both final P4 JAGS likelihood shares\n")'''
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
