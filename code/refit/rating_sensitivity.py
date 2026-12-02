"""Recompute the original full-development sensitivity and parameter summaries."""
from pathlib import Path
import hashlib
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from fit import ROOT
from publish import save

out=Path("outputs/P4/s_prior_comparison")
a,b=[pd.read_csv(ROOT/n/"latent_ratings.csv") for n in ("M1b_full_baseline","M1b_full_upper6")]
assert a.id.equals(b.id)
p=pd.read_csv(out/"parameter_comparison.csv").set_index("parameter")
terms=pd.read_csv(ROOT/"M1b_full_terms.csv").term
beta=p.loc[terms]
save(beta.rename_axis("term").reset_index(),out/"coefficient_comparison.csv")
values=[]
for model in ("M1b_full_baseline","M1b_full_upper6"):
    z=[]
    for i in range(1,5):
        with np.load(ROOT/model/f"chain_{i}.npz") as c:z.append(c["draws"][:,-1])
    values.append(np.concatenate(z))
strong=beta.lower95_upper3*beta.upper95_upper3>0
metrics={"baseline_diagnostic_pass":int(p.rhat_upper3.max()<1.01),"upper6_diagnostic_pass":int(p.rhat_upper6.max()<1.01),
         "median_absolute_theta_change":(a.latent_mean-b.latent_mean).abs().median(),
         "max_absolute_theta_change":(a.latent_mean-b.latent_mean).abs().max(),
         "within_sample_rank_spearman":a.latent_mean.corr(b.latent_mean,method="spearman"),
         "top50_overlap":len(set(a.nlargest(50,"latent_mean").id)&set(b.nlargest(50,"latent_mean").id)),
         "baseline_median_abs_adjustment":a.adjustment.abs().median(),"upper6_median_abs_adjustment":b.adjustment.abs().median(),
         "slopes_with_same_mean_sign":(np.sign(beta.mean_upper3)==np.sign(beta.mean_upper6)).sum(),"slopes":len(beta),
         "strong_baseline_effects":strong.sum(),"strong_baseline_effects_retain_direction":(np.sign(beta.mean_upper3[strong])==np.sign(beta.mean_upper6[strong])).sum(),
         "baseline_s_above_2_95":(values[0]>2.95).mean(),"upper6_s_above_5_95":(values[1]>5.95).mean()}
save(pd.DataFrame(metrics.items(),columns=["metric","value"]),out/"summary.csv")
fig,axs=plt.subplots(1,2,figsize=(8,3),layout="constrained")
for ax,upper,z in zip(axs,[3,6],values):
    ax.hist(z,bins=30,density=True);ax.axhline(1/(upper-.5),color="black",linestyle="--")
    ax.set(xlim=(.5,upper),xlabel="Shared rating SD",ylabel="Density",title=f"Prior upper bound {upper}")
fig.savefig(out/"s_prior_and_posterior.png");plt.close(fig)
p4=Path("figures/P4/presentation")
for dest,files in [("file_hashes.csv",[f for f in p4.iterdir() if f.suffix in (".png",".pdf") or f.name.endswith("_data.csv")]),
                   ("source_hashes.csv",[Path("outputs/P4/ExternalSD_6416/comparison")/f for f in ("grouped_shrinkage.csv","designer_effects.csv")])]:
    save(pd.DataFrame([(str(f),hashlib.sha256(f.read_bytes()).hexdigest()) for f in sorted(files)],columns=["path","sha256"]),p4/dest)
