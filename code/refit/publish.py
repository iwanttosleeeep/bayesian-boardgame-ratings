"""Publish project-format analytical products from the seven frozen posterior fits."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

import numpy as np
import pandas as pd
from scipy import special
from threadpoolctl import threadpool_limits

from fit import ROOT, MODELS, RatingModel, CountModel, check_inputs

RATING_PATHS = {"M1b_baseline":"ExternalSD_6416/matched_baseline",
                "M1b_external":"ExternalSD_6416/external_sd",
                "M1b_full_baseline":"baseline_development",
                "M1b_full_upper6":"sensitivity_s_upper6"}


def save(frame,path):
    path.parent.mkdir(parents=True,exist_ok=True)
    frame.to_csv(path,index=False)


def copy(src,dst):
    dst.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(src,dst)


def likelihood_share(name, target, ids):
    model = RatingModel(name)
    k = model.X.shape[1]
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        with (tmp/"matrix").open("wb") as stream:
            for j in range(1,5):
                with np.load(ROOT/name/f"chain_{j}.npz") as chain:
                    ix = np.rint(np.linspace(0,len(chain["draws"])-1,125)).astype(int)
                    z = chain["draws"][ix]
                    u = chain["designer_effects"][ix]
                mu = z[:,:k] @ model.X.T
                mu[:,model.known] += u[:,model.group]
                sigma = model.sd if model.external else z[:,-1,None]
                var = np.exp(2*z[:,k,None])+np.exp(2*z[:,k+1,None])*(~model.known)+sigma**2/model.n
                ll = -.5*(np.log(2*np.pi*var)+(model.y-mu)**2/var)
                stream.write(ll.astype("<f8").tobytes())
        np.savetxt(tmp/"ids",ids,fmt="%d")
        np.savetxt(tmp/"ix",ix+1,fmt="%d")
        target.mkdir(parents=True,exist_ok=True)
        subprocess.run(["Rscript","code/refit/package_draws.R","rating",name,str(tmp),str(target)],check=True)
        save(pd.DataFrame({"id":ids}),target/"train_game_ids.csv")


def publish_ratings(out):
    p4 = out/"outputs/P4"
    diagnostics = {}
    for name,relative in RATING_PATHS.items():
        target = p4/relative
        source = ROOT/name
        d = pd.read_csv(source/"parameters.csv")
        diagnostics[name] = d.set_index("parameter")
        for file in ("parameters.csv","summary.csv","latent_ratings.csv","inputs.json"):
            copy(source/file,target/file)
        lat = pd.read_csv(source/"latent_ratings.csv")
        if name != "M1b_full_upper6":
            share = p4/"M1b_WAIC_6489" if name=="M1b_full_baseline" else target
            likelihood_share(name,share,lat.id)
        if name in MODELS[:2]:
            for file in ("waic_pointwise.csv","holdout_pointwise.csv","holdout_ppc.csv"):
                copy(source/file,target/file)
            save(lat.rename(columns={"observed":"raw","latent_mean":"mean","observation_weight":"weight"}),
                 target/"balanced_latent_summary.csv")
    matched = p4/"ExternalSD_6416"
    train = pd.read_csv(ROOT/"M1b_train.csv")
    save(train[["id"]],matched/"train_game_ids.csv")
    table = diagnostics["M1b_baseline"].join(diagnostics["M1b_external"],lsuffix="_baseline",rsuffix="_external")
    comp = matched/"comparison"
    save(table.reset_index(),comp/"all_parameters.csv")
    terms = pd.read_csv(ROOT/"M1b_terms.csv").term
    coefs = table.loc[terms].rename_axis("term").reset_index()
    save(coefs,comp/"coefficients.csv")
    designers = pd.read_csv(ROOT/"M1b_designers.csv")
    effects = table.loc[[f"u[{i}]" for i in designers["index"]]].reset_index()
    effects["designer"] = designers.name
    effects["training_games"] = designers["index"].map(train.loc[train.known.eq(1),"designer"].value_counts())
    save(effects,comp/"designer_effects.csv")
    save(table.loc[["alpha","s","tau","sigma_d","designer_variance_fraction"]].reset_index(),comp/"scales.csv")
    copy(ROOT/"grouped_shrinkage.csv",comp/"grouped_shrinkage.csv")
    full = diagnostics["M1b_full_baseline"].join(diagnostics["M1b_full_upper6"],lsuffix="_upper3",rsuffix="_upper6")
    save(full.reset_index(),p4/"s_prior_comparison/parameter_comparison.csv")
    h = pd.read_csv(ROOT/"M1b_holdout.csv")
    meta = h[["id","n","group","designer_name","designer","y","sd"]].rename(columns={
        "group":"designer_group","designer":"training_designer_index","y":"observed_average","sd":"sd_hist"})
    ho = p4/"Holdout_3209"
    save(meta,ho/"holdout_metadata.csv")
    pair = meta[["id","n","designer_group","designer_name"]].copy()
    frames = []
    for name, label in (("M1b_baseline","matched_baseline"),("M1b_external","external_sd")):
        point=pd.read_csv(ROOT/name/"holdout_pointwise.csv")
        assert point.id.equals(meta.id)
        pair["log_predictive_density_"+name.split("_")[1]]=point.log_predictive_density
        for group in ["all",*h.group.unique()]:
            z=point if group=="all" else point.loc[h.group==group]
            frames.append(dict(model=label,group=group,games=len(z),ELPD=z.log_predictive_density.sum(),
                mean_log_predictive_density=z.log_predictive_density.mean(),
                coverage_95=z.predictive_cdf_at_observed.between(.025,.975).mean()))
    pair["external_minus_baseline"]=pair.log_predictive_density_external-pair.log_predictive_density_baseline
    save(pair,ho/"paired_log_predictive_density.csv")
    save(pd.DataFrame(frames),ho/"holdout_summary.csv")
    ppc=pd.concat([pd.read_csv(ROOT/name/"holdout_ppc.csv").assign(model=name) for name in MODELS[:2]])
    save(ppc,ho/"holdout_grouped_PPC.csv")


def count_statistics(model,z):
    # Same truncated likelihood as the sampler, evaluated in bounded game blocks.
    dev = np.zeros(len(z))
    stable = []
    ix = np.concatenate([j*1500+np.rint(np.linspace(0,1499,100)).astype(int) for j in range(4)])
    for start in range(0,len(model.y),128):
        sl=slice(start,start+128)
        y=model.y[sl]
        eta=z[:,:model.X.shape[1]]@model.X[sl].T
        mu=np.exp(eta)
        if model.nb:
            logr=z[:,-1,None]
            r=np.exp(logr)
            lp=-np.logaddexp(0.,eta-logr)
            lq=-np.logaddexp(0.,logr-eta)
            ll=special.gammaln(y+r)-special.gammaln(r)-special.gammaln(y+1)+r*lp+y*lq-np.log(special.betaincc(r,30,np.exp(lp)))
        else:
            ll=y*eta-mu-special.gammaln(y+1)-np.log(special.gammainc(30,mu))
        dev-=2*ll.sum(axis=1)
        sub=ll[ix]
        p=sub.var(axis=0,ddof=1)
        stable.append([(-2*(special.logsumexp(sub,axis=0)-np.log(len(ix))-p)).sum(),p.sum()])
    mean=z.mean(axis=0)
    if model.nb:
        mean[-1]=np.log(np.exp(z[:,-1]).mean())
    d0=-2*model.likelihood(mean)
    return dict(d_bar=dev.mean(),d_at_posterior_mean=d0,p_dic=dev.mean()-d0,dic=2*dev.mean()-d0),np.sum(stable,axis=0)


def publish_counts(out):
    p3=out/"outputs/P3"
    tab=out/"tables/P3"
    for file in (ROOT/"outputs/P3").iterdir():
        if file.is_file(): copy(file,p3/file.name)
    session=p3/"P3_session_info.txt"
    session.write_text("\n".join(line.rstrip() for line in session.read_text().splitlines())+"\n")
    copy(ROOT/"tables/P3/M2_sample_audit.csv",tab/"M2_sample_audit.csv")
    dic=[]; waic=[]; stability=[]; elpd={}; summaries={}
    dictionary=pd.read_csv(p3/"M2_parameter_dictionary.csv")
    for name in ("M2_Poisson","M2_NB","M2_NB_wide"):
        family=name.removeprefix("M2_")
        m=CountModel(name)
        params=pd.read_csv(ROOT/name/"parameters.csv")
        names=dictionary.iloc[:len(params)].reset_index(drop=True)
        assert params.parameter.tolist()==["alpha",*m.names[1:len(m.prior)],*(["r"] if m.nb else [])]
        params=params.rename(columns={"mean":"posterior_mean","sd":"posterior_sd","lower95":"q025","upper95":"q975"})
        params["parameter"]=names.parameter
        params[["term","label"]]=names[["term","label"]]
        params["model"]=family
        params["ess"]=params.bulk_ess
        summaries[family]=params.set_index("parameter")
        save(params,tab/(name+"_posterior_summary.csv"))
        save(params[["parameter","rhat","ess","bulk_ess","tail_ess","mcse_mean"]],tab/(name+"_convergence.csv"))
        with tempfile.TemporaryDirectory() as temp:
            temp=Path(temp)
            blocks=[]
            for j in range(1,5):
                with np.load(ROOT/name/f"chain_{j}.npz") as c: blocks.append(c["draws"])
            z=np.vstack(blocks)
            physical=z.copy()
            if m.nb: physical[:,-1]=np.exp(z[:,-1])
            physical.astype("<f8").tofile(temp/"matrix")
            (temp/"labels").write_text("\n".join(names.parameter)+"\n")
            subprocess.run(["Rscript","code/refit/package_draws.R","count",name,str(temp),str(p3)],check=True)
        if m.wide: continue
        effects=params.loc[~params.parameter.isin(["alpha","r"])].copy()
        for stat in ("q025","median","q975"): effects["rr_"+stat]=np.exp(effects[stat])
        save(effects,tab/(name+"_effects.csv"))
        save(pd.read_csv(ROOT/name/"count_ppc.csv").assign(model=family),tab/(name+"_PPC.csv"))
        points=pd.read_csv(ROOT/name/"waic_pointwise.csv")
        assert np.array_equal(points.id,pd.read_csv(p3/"M2_model_data.csv").id)
        elpd[family]=points.lppd-points.p_waic
        w=-2*elpd[family].sum()
        waic.append(dict(model=family,waic=w,p_waic=points.p_waic.sum(),n=len(points),posterior_draws=len(z)))
        ds,small=count_statistics(m,z)
        dic.append(dict(model=family,**ds))
        stability.append(dict(model=family,waic_400_draws=small[0],waic_6000_draws=w,
                              waic_change=w-small[0],p_waic_400_draws=small[1],p_waic_6000_draws=points.p_waic.sum()))
    for data,key in ((dic,"dic"),(waic,"waic")):
        df=pd.DataFrame(data)
        df["delta_"+key]=df[key]-df[key].min()
        save(df,tab/("M2_"+key.upper()+".csv"))
    save(pd.DataFrame(stability),tab/"M2_WAIC_stability.csv")
    diff=elpd["NB"]-elpd["Poisson"]
    save(pd.DataFrame([dict(comparison="NB minus Poisson",delta_elpd_waic=diff.sum(),
        delta_waic=-2*diff.sum(),se_delta_waic=2*np.sqrt(len(diff))*diff.std())]),tab/"M2_WAIC_difference.csv")
    cols=["posterior_mean","q025","median","q975"]
    sens=pd.concat([summaries[f][cols].rename(columns={"posterior_mean":"mean"}).add_prefix(prefix)
                    for f,prefix in (("NB","base_"),("NB_wide","wide_"))],axis=1)
    sens["median_difference"]=sens.wide_median-sens.base_median
    save(sens.reset_index(),tab/"M2_prior_sensitivity.csv")


if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("section",choices=["ratings","counts"])
    p.add_argument("--destination",type=Path,default=Path("."))
    args=p.parse_args()
    with threadpool_limits(limits=1):
        for name in MODELS: check_inputs(name)
        (publish_ratings if args.section=="ratings" else publish_counts)(args.destination)
