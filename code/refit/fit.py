"""Refit the published likelihoods on corrected inputs with independent MH chains."""
import argparse
import hashlib
import json
import os
from pathlib import Path

import numpy as np
import pandas as pd
from scipy import linalg, optimize, special
from scipy.optimize._numdiff import approx_derivative
from threadpoolctl import threadpool_limits

ROOT = Path(os.environ.get("STAT6106_REFIT_DIR", "outputs/designer_correction"))
MODELS = ("M1b_baseline", "M1b_external", "M2_Poisson", "M2_NB", "M1b_full_baseline", "M1b_full_upper6", "M2_NB_wide")


class RatingModel:
    """Integrate each Gaussian designer intercept; sample it conditionally after MH."""

    def __init__(self, name):
        prefix = "M1b_full" if "_full_" in name else "M1b"
        self.upper6 = name.endswith("upper6")
        d = pd.read_csv(ROOT / f"{prefix}_train.csv")
        terms = pd.read_csv(ROOT / f"{prefix}_terms.csv")
        self.X = np.column_stack([np.ones(len(d)), d[terms.term].values])
        self.y = d.y.values
        self.known = d.known.values.astype(bool)
        self.group = d.designer.values[self.known] - 1
        self.J = self.group.max() + 1
        self.n = d.n.values
        self.sd = d.sd.values
        self.external = name.endswith("external")
        self.precision = 1 / np.r_[1., terms.prior_sd.values]**2
        self.center = np.zeros(len(self.precision))
        self.center[0] = 6.4
        self.initial = np.r_[self.center, np.log([.45,.45])]
        self.names = ["alpha", *terms.term, "log_tau", "log_sigma_d"]

    def parts(self, v, s):
        tau2, sig2 = np.exp(2*v[-2:])
        w = 1 / (tau2 + (self.sd**2 if self.external else s*s)/self.n + (~self.known)*sig2)
        resid = self.y - self.X @ v[:-2]
        sw = np.bincount(self.group, weights=w[self.known], minlength=self.J)
        sr = np.bincount(self.group, weights=(w*resid)[self.known], minlength=self.J)
        den = 1/sig2 + sw
        return tau2,sig2,w,resid,sw,sr,den

    def evaluate(self, v, s=2.98, gradient=False):
        tau2,sig2,w,resid,sw,sr,den = self.parts(v,s)
        a = v[:-2] - self.center
        lp = .5*(np.log(w).sum() - np.log1p(sig2*sw).sum() -
                 np.dot(w,resid*resid) + np.dot(sr,sr/den) - np.dot(self.precision*a,a))
        # Half-Cauchy(1) for tau, half-Normal(0.5) for sigma_d, log-scale Jacobians.
        lp += v[-2] - np.log1p(tau2) + v[-1] - 2*sig2
        if not gradient:
            return lp
        solved = w*resid
        solved[self.known] -= w[self.known]*(sr/den)[self.group]
        diag = w.copy()
        diag[self.known] -= w[self.known]**2 / den[self.group]
        g = solved**2 - diag
        gt = tau2*g.sum() + 1 - 2*tau2/(1+tau2)
        gd = sig2*(g[~self.known].sum() +
                   ((sr/(1+sw*sig2))**2 - sw/(1+sw*sig2)).sum()) + 1 - 4*sig2
        return lp, np.r_[self.X.T@solved-self.precision*a, gt,gd]

    def proposal(self):
        mid = 4.03 if self.upper6 else 2.98
        def obj(z):
            val,grad = self.evaluate(z, mid, gradient=True)
            return -val,-grad
        fit = optimize.minimize(obj,self.initial,jac=True,method="L-BFGS-B",
                                bounds=[(None,None)]*(len(self.initial)-2)+[(-4,1)]*2,
                                options={"ftol":1e-14,"gtol":2e-5,"maxiter":1500})
        h = -approx_derivative(lambda z:self.evaluate(z,mid, gradient=True)[1],fit.x)
        cov = linalg.inv((h+h.T)/2)
        return fit.x, linalg.cholesky(cov,lower=True)

    def conditional(self,v,s,rng):
        _,_,_,_,_,sr,den = self.parts(v,s)
        return sr/den + rng.normal(size=self.J)/np.sqrt(den)


class CountModel:
    def __init__(self,name):
        d = pd.read_csv(ROOT / "outputs/P3/M2_model_data.csv")
        self.y = d.users_rated.values
        self.nb = name.startswith("M2_NB")
        self.wide = name.endswith("_wide")
        family = name.removeprefix("M2_")
        center = pd.read_csv(ROOT / f"{family}_initial_center.csv",index_col=0)
        self.initial = center.iloc[:,0].values
        terms = d.drop(columns=["id","users_rated","z_game_age"])
        self.X = np.column_stack([np.ones(len(d)), terms.values, d.z_game_age.values])
        self.names = ["alpha",*terms.columns,"z_game_age"]+(["log_r"] if self.nb else [])
        self.prior = np.zeros(self.X.shape[1])
        self.prior[0] = np.log(np.median(self.y))
        self.precision = np.full(len(self.prior),.25 if self.wide else 1.)
        self.precision[0] = .25
        self.precond = linalg.cholesky(pd.read_csv(ROOT / f"{family}_initial_cov.csv",index_col=0).values,lower=True)
        self.unique_y,self.index,self.freq = np.unique(self.y,return_inverse=True,return_counts=True)
        self.log_factorial = special.gammaln(self.y+1.)
        self.sum_factorial = self.log_factorial.sum()

    def likelihood(self,z,pointwise=False):
        eta = self.X @ z[:self.X.shape[1]]
        mu = np.exp(eta)
        if self.nb:
            r = np.exp(z[-1])
            lp = -np.logaddexp(0.,eta-z[-1])
            lq = -np.logaddexp(0.,z[-1]-eta)
            norm = np.log(special.betaincc(r,30,np.exp(lp)))
            gamma_part = special.gammaln(self.unique_y+r) - special.gammaln(r)
            ll = r*lp + self.y*lq - norm
            if pointwise:
                return ll + gamma_part[self.index] - self.log_factorial
            return ll.sum()+np.dot(self.freq,gamma_part)-self.sum_factorial
        ll = self.y*eta - mu - np.log(special.gammainc(30,mu))
        return ll-self.log_factorial if pointwise else ll.sum()-self.sum_factorial

    def evaluate(self,z,s=None):
        b = z[:len(self.prior)]-self.prior
        lp = self.likelihood(z)-.5*np.dot(self.precision*b,b)
        if self.nb:
            lp += (1 if self.wide else 2)*z[-1]-.1*np.exp(z[-1])  # Gamma prior and log-scale Jacobian
        return lp

    def proposal(self):
        # Recenter on the corrected data in whitened coordinates. The MH
        # correction below uses the full likelihood and prior for every proposal.
        L = self.precond
        def obj(u):
            z = self.initial + L@u
            return -self.evaluate(z)
        if self.nb:
            def grad(u):
                return approx_derivative(obj,u,abs_step=1e-3).ravel()
        else:
            def grad(u):
                z = self.initial + L@u
                eta=self.X@z
                mu=np.exp(eta)
                tail=special.gammainc(30,mu)
                adj=np.exp(29*eta-mu-special.gammaln(30.))/tail
                return -L.T@(self.X.T@(self.y-mu*(1+adj)) - self.precision*(z-self.prior))
        fit=optimize.minimize(obj,np.zeros(len(self.initial)),jac=grad,method="BFGS",
                              options={"gtol":.002,"maxiter":100})
        # The old covariance is an efficient proposal scale even when the corrected
        # Poisson mode moves; use corrected curvature for its narrow posterior.
        if not self.nb:
            h=approx_derivative(grad,fit.x,abs_step=.002)
            L=L@linalg.cholesky(linalg.inv((h+h.T)/2),lower=True)
        return self.initial+self.precond@fit.x,L


def input_record(name):
    if name.startswith("M1b"):
        prefix = "M1b_full" if "_full_" in name else "M1b"
        files = [f"{prefix}_{kind}.csv" for kind in ("train", "terms", "designers")]
        if prefix == "M1b":
            files.append("M1b_holdout.csv")
    else:
        family = name.removeprefix("M2_")
        files = ["outputs/P3/M2_model_data.csv", "outputs/P3/M2_design.rds",
                 f"{family}_initial_center.csv", f"{family}_initial_cov.csv"]
    return {"model": name, "sampler_version": 1,
            "inputs": {f: hashlib.sha256((ROOT / f).read_bytes()).hexdigest() for f in files}}


def check_inputs(name):
    folder = ROOT / name
    manifest = folder / "inputs.json"
    current = input_record(name)
    if manifest.exists():
        if current != json.loads(manifest.read_text()):
            raise ValueError(f"Changed model inputs for {name}. Use a fresh output directory.")
    elif any(folder.iterdir()):
        raise ValueError(f"Missing input manifest for existing output in {folder}.")
    else:
        manifest.write_text(json.dumps(current, indent=2) + "\n")


def run(model_name, kept, thin, burn):
    model=RatingModel(model_name) if model_name.startswith("M1b") else CountModel(model_name)
    baseline=isinstance(model,RatingModel) and not model.external
    out=ROOT/model_name
    out.mkdir(exist_ok=True)
    check_inputs(model_name)
    proposal=out/"proposal.npz"
    if proposal.exists():
        with np.load(proposal) as f: center,chol=f["center"],f["chol"]
    else:
        center,chol=model.proposal()
        np.savez(proposal,center=center,chol=chol)
    slope=np.zeros(len(center))
    if baseline and model.upper6:
        # Recenter the proposal along the conditional mode as the noise SD varies.
        change=(model.evaluate(center,4.031,True)[1]-model.evaluate(center,4.029,True)[1])/.002
        slope=chol@(chol.T@change)
    dim=len(center)
    df=45.
    for chain in range(1,5):
        path=out/f"chain_{chain}.npz"
        seed=610600+100*MODELS.index(model_name)+chain
        labels=model.names+(["s"] if baseline else [])
        if path.exists():
            with np.load(path) as f:
                compatible=(f["draws"].shape==(kept,len(labels)) and list(f["names"])==labels
                            and f["seed"]==seed and f["thin"]==thin and f["burn"]==burn)
                if not compatible:
                    raise ValueError(f"Checkpoint settings differ in {path}. Use a fresh output directory.")
            continue
        rng=np.random.default_rng(seed)
        def propose():
            e=rng.normal(size=dim)*np.sqrt(df/rng.chisquare(df))
            v=center+chol@e
            logq=-.5*(df+dim)*np.log1p(np.dot(e,e)/df)
            s=None
            if baseline and model.upper6:
                s=rng.normal(4.03,.14)
                while not .5<s<6:
                    s=rng.normal(4.03,.14)
                logq-=.5*((s-4.03)/.14)**2
                v+=slope*(s-4.03)
            elif baseline:
                # Exponential distance from the upper bound, truncated to the prior support.
                gap=rng.exponential(.021)
                while gap >= 2.5:
                    gap=rng.exponential(.021)
                s=3-gap
                logq-=gap/.021
            return v,s,model.evaluate(v,s)-logq
        x,s,weight=propose()
        draws=np.empty((kept,dim+int(baseline)))
        u=np.empty((kept,model.J),dtype=np.float64) if isinstance(model,RatingModel) else None
        accepted=0
        for i in range(burn+thin*kept):
            v,ss,w=propose()
            if np.log(rng.uniform()) < w-weight:
                x,s,weight=v,ss,w
                accepted+=int(i>=burn)
            if i>=burn and (i-burn+1)%thin==0:
                j=(i-burn)//thin
                draws[j,:dim]=x
                if baseline:draws[j,-1]=s
                if u is not None:u[j]=model.conditional(x,s,rng)
        data=dict(draws=draws,names=labels,
                  seed=seed,accepted=accepted,thin=thin,burn=burn)
        if u is not None:data["designer_effects"]=u
        tmp=path.with_suffix(".tmp.npz")
        np.savez(tmp,**data)
        tmp.replace(path)
        print(model_name,chain,"kept",kept,"acceptance",accepted/(kept*thin),flush=True)

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("model",choices=MODELS)
    parser.add_argument("--kept",type=int,default=1500)
    parser.add_argument("--thin",type=int,default=3)
    parser.add_argument("--burn",type=int,default=500)
    args=parser.parse_args()
    with threadpool_limits(limits=1):
        run(args.model,args.kept,args.thin,args.burn)
