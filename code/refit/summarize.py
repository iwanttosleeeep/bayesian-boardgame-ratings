"""Summarize new chains, check their densities, and score the published cohorts."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

import numpy as np
import pandas as pd
from scipy import special, stats, linalg
from threadpoolctl import threadpool_limits
from fit import ROOT, MODELS, RatingModel, CountModel, check_inputs


def rating_check(model,v,s):
    # Independent dense marginal MVN evaluations grouped by designer, with the
    # residuals of missing/anonymous games integrated individually.
    from scipy.linalg import solve_triangular
    t2,sd2,w,resid,_,_,_=model.parts(v,s)
    known=model.known
    normal_var=t2+(model.sd**2 if model.external else s**2)/model.n
    y=model.y-model.X@v[:-2]
    ll=-.5*np.sum(np.log(normal_var[~known]+sd2)+y[~known]**2/(normal_var[~known]+sd2))
    named_by_group=np.argsort(model.group)
    groups=np.split(np.flatnonzero(known)[named_by_group],
                    np.cumsum(np.bincount(model.group))[:-1])
    for ix in groups:
        cov=np.diag(normal_var[ix])+sd2
        ch=linalg.cholesky(cov,lower=True)
        r=solve_triangular(ch,y[ix],lower=True)
        ll-=np.log(ch.diagonal()).sum()+.5*r@r
    b=v[:-2]-model.center
    direct=ll-.5*np.dot(model.precision*b,b)+v[-2]-np.log1p(t2)+v[-1]-2*sd2
    return abs(direct-model.evaluate(v,s))


def count_check(model,z):
    # Use base R's native truncated distributions on the entire corrected design.
    with tempfile.TemporaryDirectory() as tmp:
        par=Path(tmp)/"parameters"; np.savetxt(par,z)
        src="""a<-commandArgs(TRUE); d<-readRDS(a[1]); z<-scan(a[2],quiet=TRUE)
        k<-ncol(d$X); eta<-as.numeric(z[1]+d$X%*%z[1+seq_len(k)]+z[k+2]*d$age);mu<-exp(eta)
        ll<-if(a[3]=="nb"){r<-exp(tail(z,1));dnbinom(d$y,size=r,mu=mu,log=TRUE)-pnbinom(29,size=r,mu=mu,lower.tail=FALSE,log.p=TRUE)}else{dpois(d$y,mu,log=TRUE)-ppois(29,mu,lower.tail=FALSE,log.p=TRUE)}
        con<-file(a[4],"wb");writeBin(ll,con,endian="little");close(con)"""
        ref=Path(tmp)/"ll.bin"
        subprocess.run(["Rscript","-e",src,str(ROOT/"outputs/P3/M2_design.rds"),str(par),
                        "nb" if model.nb else "poisson",str(ref)],check=True)
        return np.max(np.abs(model.likelihood(z,pointwise=True)-np.fromfile(ref,"<f8")))


def diagnostics(model,name,chains,folder):
    dnames=list(chains[0]["names"])
    if isinstance(model,RatingModel):
        dnames += [f"u[{j}]" for j in range(1,model.J+1)]+["designer_variance_fraction"]
    dnames=[key.removeprefix("log_") if key in ("log_tau","log_sigma_d","log_r") else key for key in dnames]
    with tempfile.TemporaryDirectory() as tmp:
        data=Path(tmp)/"draws.bin";labels=Path(tmp)/"labels"
        with data.open("wb") as f:
            for c in chains:
                x=c["draws"].copy()
                for k,key in enumerate(c["names"]):
                    if key in ("log_tau","log_sigma_d","log_r"): x[:,k]=np.exp(x[:,k])
                if isinstance(model,RatingModel):
                    sd2=x[:,dnames.index("sigma_d")]**2
                    frac=sd2/(sd2+x[:,dnames.index("tau")]**2)
                    x=np.column_stack((x,c["designer_effects"],frac))
                f.write(x.astype("<f8",copy=False).tobytes(order="F"))
        labels.write_text("\n".join(dnames)+"\n")
        subprocess.run(["Rscript","code/refit/diagnostics.R",str(data),str(len(chains[0]["draws"])),
                        str(len(dnames)),"4",str(labels),str(folder/"parameters.csv")],check=True)


def waic(ll):
    return special.logsumexp(ll,axis=0)-np.log(ll.shape[0]),np.var(ll,axis=0,ddof=1)


def score_rating(model,name,chains,folder):
    hold=pd.read_csv(ROOT/"M1b_holdout.csv")
    x=np.column_stack([np.ones(len(hold)),hold[pd.read_csv(ROOT/"M1b_terms.csv").term].values])
    raw_sd=hold.sd.to_numpy()
    known=np.flatnonzero(hold.known.to_numpy())
    index=hold.designer.to_numpy()[known]-1
    logsum=np.full(len(hold),-np.inf)
    cdf_sum=np.zeros(len(hold))
    dev_ll=[];seen_count=0
    for chain in chains:
        ds=chain["draws"];u=chain["designer_effects"]
        base=ds[:,:len(model.precision)]
        tau,sigma=np.exp(ds[:,len(model.precision):len(model.precision)+2]).T
        for start in range(0,len(ds),100):
            sl=slice(start,start+100)
            mu=base[sl]@x.T
            mu[:,known]+=u[sl][:,index]
            noise=raw_sd**2 if model.external else ds[sl,-1,None]**2
            var=tau[sl,None]**2+sigma[sl,None]**2*(1-hold.known.to_numpy())+noise/hold.n.to_numpy()
            ll=-.5*(np.log(2*np.pi*var)+(hold.y.to_numpy()-mu)**2/var)
            logsum=np.logaddexp(logsum,special.logsumexp(ll,axis=0))
            cdf_sum+=special.ndtr((hold.y.to_numpy()-mu)/np.sqrt(var)).sum(axis=0)
            seen_count+=len(ll)
        # Same 125 regularly spaced draws per chain as the published 500-draw WAIC.
        ix=np.rint(np.linspace(0,len(ds)-1,125)).astype(int)
        mu=base[ix]@model.X.T
        mu[:,model.known]+=u[ix][:,model.group]
        noise=model.sd**2 if model.external else ds[ix,-1,None]**2
        var=tau[ix,None]**2+sigma[ix,None]**2*(~model.known)+noise/model.n
        dev_ll.append(-.5*(np.log(2*np.pi*var)+(model.y-mu)**2/var))
    hold=hold[["id","group","designer_name"]].copy()
    hold["log_predictive_density"]=logsum-np.log(seen_count)
    hold["predictive_cdf_at_observed"]=cdf_sum/seen_count
    hold.to_csv(folder/"holdout_pointwise.csv",index=False)
    lppd,p=waic(np.vstack(dev_ll))
    pd.DataFrame({"id":pd.read_csv(ROOT/"M1b_train.csv").id,"lppd":lppd,"p_waic":p}).to_csv(folder/"waic_pointwise.csv",index=False)
    return {"holdout_games":len(hold),"holdout_elpd":hold.log_predictive_density.sum(),
            "waic":-2*np.sum(lppd-p),"p_waic":p.sum(),"waic_draws":len(dev_ll)*125}


def score_counts(model,chains,folder):
    ds=np.vstack([c["draws"] for c in chains]);lppds=[];penalties=[]
    # Evaluate all retained draws, processing small blocks of games to bound memory.
    for start in range(0,len(model.y),128):
        sl=slice(start,start+128);y=model.y[sl]
        eta=ds[:,:len(model.prior)]@model.X[sl].T
        mu=np.exp(eta)
        if model.nb:
            logr=ds[:,-1,None];r=np.exp(logr)
            lp=-np.logaddexp(0.,eta-logr)
            lq=-np.logaddexp(0.,logr-eta)
            ll=(special.gammaln(y+r)-special.gammaln(r)-special.gammaln(y+1)+r*lp+y*lq
                -np.log(special.betaincc(r,30,np.exp(lp))))
        else:
            ll=y*eta-mu-special.gammaln(y+1)-np.log(special.gammainc(30,mu))
        assert np.all(np.isfinite(ll))
        lpblock,pblock=waic(ll);lppds.extend(lpblock);penalties.extend(pblock)
    t=pd.DataFrame({"id":pd.read_csv(ROOT/"outputs/P3/M2_model_data.csv").id,"lppd":lppds,"p_waic":penalties})
    t.to_csv(folder/"waic_pointwise.csv",index=False)
    return {"waic":-2*(t.lppd-t.p_waic).sum(),"p_waic":t.p_waic.sum(),"waic_draws":len(ds)}


def main(name):
    folder=ROOT/name
    check_inputs(name)
    model=RatingModel(name) if name.startswith("M1b") else CountModel(name)
    chains=[]
    for j in range(1,5):
        with np.load(folder/f"chain_{j}.npz") as f:
            chains.append(dict(f))
    assert all(np.isfinite(c["draws"]).all() for c in chains)
    checks=[]
    for c in chains:
        x=c["draws"][0]
        if isinstance(model,RatingModel):
            checks.append(rating_check(model,x if model.external else x[:-1],None if model.external else x[-1]))
        else:
            checks.append(count_check(model,x))
    assert max(checks)<1e-6,checks
    diagnostics(model,name,chains,folder)
    if "_full_" in name or name.endswith("_wide"):
        scores={}
    elif isinstance(model,RatingModel):
        scores=score_rating(model,name,chains,folder)
    else:
        scores=score_counts(model,chains,folder)
    d=pd.read_csv(folder/"parameters.csv")
    assert np.isfinite(d[["rhat","bulk_ess","tail_ess","mcse_mean"]]).all().all()
    info={"model":name,"train_games":len(model.y),"chains":len(chains),
          "retained":sum(len(c["draws"]) for c in chains),"max_rhat":d.rhat.max(),
          "min_bulk_ess":d.bulk_ess.min(),"min_tail_ess":d.tail_ess.min(),
          "max_mcse_over_sd":(d.mcse_mean/d.sd).max(),"max_density_check_error":max(checks),**scores}
    pd.DataFrame([info]).to_csv(folder/"summary.csv",index=False)
    print(info,flush=True)

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("model",choices=MODELS)
    with threadpool_limits(limits=1):
        main(parser.parse_args().model)
