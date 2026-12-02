"""Project-format M1b prediction, sensitivity and diagnostic exports from saved draws."""
from pathlib import Path
import numpy as np
import pandas as pd
from scipy.special import ndtr
from threadpoolctl import threadpool_limits
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

from fit import ROOT, MODELS, RatingModel
from publish import RATING_PATHS, save
from compare import draws_for_ppc


def masks(n):
    return {"all":np.ones(len(n),bool),"n30_40":n<=40,"n41_99":(n>40)&(n<100),
            "n100_200":(n>=100)&(n<=200),"n201_999":(n>200)&(n<1000),
            "n1000_5000":(n>=1000)&(n<=5000),"n5000plus":n>5000}


def ppc(y,rep,groups):
    rows=[]
    for g,ix in groups.items():
        a=rep[:,ix]
        if a.shape[1]<2: continue
        row={"group":g,"games":ix.sum()}
        for key,v,obs in [("mean",a.mean(axis=1),y[ix].mean()),
                          ("variance",a.var(axis=1,ddof=1),y[ix].var(ddof=1))]:
            row["observed_"+key]=obs
            for suffix,val in zip(("low","median","high"),np.quantile(v,[.025,.5,.975])):
                row["predictive_"+key+"_"+suffix]=val
        rows.append(row)
    return pd.DataFrame(rows)


def holdout_products(name,m,folder):
    d=pd.read_csv(ROOT/"M1b_holdout.csv")
    x=np.column_stack([np.ones(len(d)),d[pd.read_csv(ROOT/"M1b_terms.csv").term]])
    known=d.known.to_numpy(bool); k=x.shape[1]
    ds=[]; us=[]
    for j in range(1,5):
        with np.load(ROOT/name/f"chain_{j}.npz") as c:
            ds.append(c["draws"]); us.append(c["designer_effects"][:,np.unique(d.designer[known])-1])
    z=np.vstack(ds); u=np.vstack(us)
    labels=np.unique(d.designer[known]); idx=np.searchsorted(labels,d.designer)
    data=[]
    for start in range(0,len(d),64):
        sl=slice(start,start+64)
        mu=z[:,:k]@x[sl].T
        seen=known[sl];mu[:,seen]+=u[:,idx[sl][seen]]
        noise=d.sd.to_numpy()[sl] if m.external else z[:,-1,None]
        var=np.exp(2*z[:,k,None])+np.exp(2*z[:,k+1,None])*(~seen)+noise**2/d.n.to_numpy()[sl]
        sd=np.sqrt(var)
        bounds=[]
        for prob in (.025,.975):
            lo=np.min(mu-8*sd,axis=0);hi=np.max(mu+8*sd,axis=0)
            for _ in range(29):
                mid=(lo+hi)/2
                below=ndtr((mid-mu)/sd).mean(axis=0)<prob
                lo=np.where(below,mid,lo);hi=np.where(below,hi,mid)
            bounds.append((hi+lo)/2)
        data.append(np.stack([mu.mean(axis=0),*bounds,np.sqrt(var.mean(axis=0)+mu.var(axis=0))],axis=1))
    values=np.vstack(data)
    point=pd.read_csv(ROOT/name/"holdout_pointwise.csv")
    assert point.id.equals(d.id)
    pred=d[["id","n","group","designer_name","y","sd"]].rename(columns={"group":"designer_group","y":"observed_average","sd":"sd_hist"})
    pred[["predictive_mean","predictive_lower","predictive_upper","predictive_sd"]]=values
    pred["log_predictive_density"]=point.log_predictive_density
    pred["covered_95"]=point.predictive_cdf_at_observed.between(.025,.975)
    pred["interval_width"]=pred.predictive_upper-pred.predictive_lower
    assert np.array_equal(pred.covered_95,pred.observed_average.between(pred.predictive_lower,pred.predictive_upper))
    save(pred,folder/"holdout_game_predictions.csv")
    # Reuse the published PPC's 50 draws per chain, seed and shared unseen effects.
    rng=np.random.default_rng(120261202+MODELS.index(name))
    unseen=d.group.eq("unseen_named").values
    names,unseen_ix=np.unique(d.loc[unseen,"designer_name"],return_inverse=True)
    anon=~(known|unseen)
    replicates=[]
    for j in range(1,5):
        z,u=draws_for_ppc(ROOT/name/f"chain_{j}.npz")
        mu=z[:,:k]@x.T
        mu[:,known]+=u[:,d.designer.values[known]-1]
        sigma=np.exp(z[:,k+1,None])
        mu[:,unseen]+=(rng.normal(size=(len(z),len(names)))*sigma)[:,unseen_ix]
        mu[:,anon]+=rng.normal(size=(len(z),anon.sum()))*sigma
        noise=d.sd.values if m.external else z[:,-1,None]
        replicates.append(rng.normal(mu,np.sqrt(np.exp(2*z[:,k,None])+noise**2/d.n.values)))
    groups=masks(d.n.values)
    groups.update({g:(d.group==g).values for g in d.group.unique()})
    summary=ppc(d.y.values,np.vstack(replicates),groups)
    save(summary,folder/"holdout_grouped_PPC.csv")
    return summary


def output(out):
    p4=out/"outputs/P4"
    dev=[]; hold=[]
    for name,target in RATING_PATHS.items():
        m=RatingModel(name);k=m.X.shape[1];reps=[]; scales=[]
        rng=np.random.default_rng(610690+MODELS.index(name))
        folder=p4/target
        prefix="M1b_full" if "_full_" in name else "M1b"
        games=pd.read_csv(ROOT/f"{prefix}_train.csv")
        save(pd.read_csv(ROOT/f"{prefix}_terms.csv"),folder/"design_columns.csv")
        designers=pd.read_csv(ROOT/f"{prefix}_designers.csv").rename(columns={"name":"designer"})
        save(designers,folder/"designer_mapping.csv")
        save(games[["id"]],folder/"train_game_ids.csv")
        for j in range(1,5):
            z,u=draws_for_ppc(ROOT/name/f"chain_{j}.npz")
            mu=z[:,:k]@m.X.T;mu[:,m.known]+=u[:,m.group]
            noise=m.sd if m.external else z[:,-1,None]
            variance=np.exp(2*z[:,k,None])+np.exp(2*z[:,k+1,None])*(~m.known)+noise**2/m.n
            reps.append(rng.normal(mu,np.sqrt(variance)))
            with np.load(ROOT/name/f"chain_{j}.npz") as chain:
                samples=chain["draws"]
                scales.append(np.exp(samples[:,k:k+2]) if m.external else np.column_stack((np.exp(samples[:,k:k+2]),samples[:,-1])))
        pred=ppc(m.y,np.vstack(reps),masks(m.n))
        save(pred,folder/"development_PPC.csv")
        if name in MODELS[:2]:
            dev.append(pred.assign(model=name))
            label="external_sd" if m.external else "matched_baseline"
            hold.append(holdout_products(name,m,p4/"Holdout_3209"/label).assign(model=label))
        labels=["tau","sigma_d"]+([] if m.external else ["s"])
        for metric in ("traces","autocorrelation","joint_posterior"):
            fig,axes=plt.subplots(len(labels),1,figsize=(7,2*len(labels)),layout="constrained")
            for col,(ax,label) in enumerate(zip(axes,labels)):
                for chain in scales:
                    v=chain[:,col]
                    if metric=="traces": ax.plot(v,lw=.4,alpha=.8);ax.set_xlabel("Retained draw")
                    elif metric=="autocorrelation":
                        centered=v-v.mean(); ac=np.correlate(centered,centered,"full")[len(v)-1:]
                        ax.plot(ac[:41]/ac[0],lw=.8);ax.set_xlabel("Lag")
                    else:
                        other=(col+1)%len(labels);ax.scatter(chain[::5,other],v[::5],s=1,alpha=.3);ax.set_xlabel(labels[other])
                ax.set_ylabel(label)
            fig.savefig(folder/f"scale_{metric}.png",dpi=140);plt.close(fig)
    comp=p4/"ExternalSD_6416/comparison"
    save(pd.concat(dev),comp/"PPC_comparison.csv")
    save(pd.concat(hold),p4/"Holdout_3209/holdout_grouped_PPC.csv")
    for a,b,folder,other in [("M1b_baseline","M1b_external",comp,"external"),
                             ("M1b_full_baseline","M1b_full_upper6",p4/"s_prior_comparison","upper6")]:
        first,second=[pd.read_csv(ROOT/i/"latent_ratings.csv") for i in (a,b)]
        assert first.id.equals(second.id)
        pairs=first[["id","n","observed"]].copy()
        pairs["baseline_mean"]=first.latent_mean;pairs[other+"_mean"]=second.latent_mean
        pairs["mean_change"]=second.latent_mean-first.latent_mean
        save(pairs,folder/("latent_changes.csv" if other=="external" else "per_game_changes.csv"))
        fig,ax=plt.subplots(layout="constrained");ax.scatter(pairs.n,pairs.mean_change,s=1,alpha=.4)
        ax.set(xscale="log",xlabel="Number of ratings",ylabel=other+" minus baseline latent mean")
        ax.axhline(0,color="black",lw=.5);fig.savefig(folder/("latent_changes.png" if other=="external" else "latent_sensitivity.png"));plt.close(fig)
        if other=="upper6":
            df=[]
            n=first.n
            for g,ix in {"all":n>0,"n30_100":n<=100,"n101_1000":n.between(101,1000),"n1000plus":n>1000}.items():
                df.append(dict(group=g,games=ix.sum(),median_absolute_theta_change=pairs.mean_change[ix].abs().median(),
                    baseline_median_abs_adjustment=first.adjustment[ix].abs().median(),upper6_median_abs_adjustment=second.adjustment[ix].abs().median(),
                    baseline_mean_weight=first.observation_weight[ix].mean(),upper6_mean_weight=second.observation_weight[ix].mean()))
            save(pd.DataFrame(df),folder/"grouped_shrinkage.csv")
    eff=pd.read_csv(comp/"designer_effects.csv")
    fig,ax=plt.subplots(layout="constrained");ax.scatter(eff.mean_baseline,eff.mean_external,s=2,alpha=.4)
    ax.axline((0,0),slope=1,color="black",lw=.5);ax.set(xlabel="Baseline designer effect",ylabel="External-SD designer effect")
    fig.savefig(comp/"designer_effects.png");plt.close(fig)


if __name__=="__main__":
    with threadpool_limits(limits=1): output(Path("."))
