"""Recover each training game's latent rating from the corrected M1b posteriors."""
import numpy as np
import pandas as pd
from threadpoolctl import threadpool_limits

from fit import MODELS, ROOT, RatingModel, check_inputs


def summarize_latent(name):
    check_inputs(name)
    model = RatingModel(name)
    rng = np.random.default_rng(6106700 + MODELS.index(name))
    prefix = "M1b_full" if "_full_" in name else "M1b"
    ids = pd.read_csv(ROOT / f"{prefix}_train.csv", usecols=["id"]).id
    total = np.zeros(len(ids))
    weights = np.zeros(len(ids))
    simulated = []
    count = 0
    k = model.X.shape[1]
    for j in range(1, 5):
        with np.load(ROOT / name / f"chain_{j}.npz") as chain:
            ds = chain["draws"]
            u = chain["designer_effects"]
        retained = np.rint(np.linspace(0, len(ds)-1, 125)).astype(int)
        for start in range(0, len(ds), 100):
            batch = ds[start:start+100]
            mu = batch[:, :k] @ model.X.T
            mu[:, model.known] += u[start:start+100, model.group]
            latent_var = np.exp(2*batch[:, k, None]) + np.exp(2*batch[:, k+1, None]) * (~model.known)
            noise_sd = model.sd if model.external else batch[:, -1, None]
            noise_var = noise_sd**2 / model.n
            weight = latent_var / (latent_var + noise_var)
            center = weight*model.y + (1-weight)*mu
            total += center.sum(axis=0)
            weights += weight.sum(axis=0)
            count += len(batch)
            ix = retained[(retained >= start) & (retained < start+len(batch))] - start
            simulated.append(rng.normal(center[ix], np.sqrt(weight*noise_var)[ix]))
    samples = np.vstack(simulated)
    assert len(samples) == 500 and np.isfinite(samples).all()
    lo, hi = np.quantile(samples, [.025,.975], axis=0)
    result = pd.DataFrame(dict(id=ids, n=model.n, observed=model.y, latent_mean=total/count,
                               lower95=lo, upper95=hi, observation_weight=weights/count))
    result["adjustment"] = result.latent_mean-result.observed
    result.to_csv(ROOT / name / "latent_ratings.csv", index=False)
    return result


def main():
    ratings = {name: summarize_latent(name) for name in MODELS if name.startswith("M1b")}
    baseline, external = ratings["M1b_baseline"], ratings["M1b_external"]
    np.testing.assert_array_equal(baseline.id, external.id)
    n = baseline.n
    groups = {"all": n>=30, "n30_40": n<=40, "n30_100": n<=100,
              "n100_200": n.between(100,200), "n1000_5000": n.between(1000,5000), "n5000plus": n>5000}
    rows = []
    for group, mask in groups.items():
        row = dict(group=group, games=int(mask.sum()))
        for label, frame in (("baseline",baseline), ("external",external)):
            subset = frame.loc[mask]
            row[label+"_median_abs_adjustment"] = subset.adjustment.abs().median()
            row[label+"_mean_weight"] = subset.observation_weight.mean()
        rows.append(row)
    pd.DataFrame(rows).to_csv(ROOT/"grouped_shrinkage.csv",index=False)


if __name__ == "__main__":
    with threadpool_limits(limits=1):
        main()
