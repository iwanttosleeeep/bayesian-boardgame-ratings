"""Combine corrected fits with the frozen scores for models without designer inputs."""
from itertools import combinations
from pathlib import Path
import subprocess
import tempfile

import numpy as np
import pandas as pd
from threadpoolctl import threadpool_limits

from fit import MODELS, ROOT, check_inputs


def draws_for_ppc(file):
    with np.load(file) as chain:
        ix = np.rint(np.linspace(0, len(chain["draws"]) - 1, 50)).astype(int)
        ds = chain["draws"][ix]
        u = chain["designer_effects"][ix] if "designer_effects" in chain else None
    return ds, u


def holdout_ppc(name, hold, coverage):
    rng = np.random.default_rng(120261202 + MODELS.index(name))
    terms = pd.read_csv(ROOT / "M1b_terms.csv").term
    x = np.column_stack([np.ones(len(hold)), hold[terms].values])
    known = hold.known.to_numpy(dtype=bool)
    seen = hold.loc[known, "designer"].to_numpy() - 1
    unseen = hold.group.eq("unseen_named").to_numpy()
    new_groups, new_index = np.unique(hold.loc[unseen, "designer_name"], return_inverse=True)
    anonymous = ~(known | unseen)
    replicates = []
    for i in range(1, 5):
        ds, u = draws_for_ppc(ROOT / name / f"chain_{i}.npz")
        k = x.shape[1]
        mu = ds[:, :k] @ x.T
        tau, sigma = np.exp(ds[:, k:k+2]).T
        mu[:, known] += u[:, seen]
        random_intercepts = rng.normal(size=(len(ds), len(new_groups))) * sigma[:, None]
        mu[:, unseen] += random_intercepts[:, new_index]
        mu[:, anonymous] += rng.normal(size=(len(ds), anonymous.sum())) * sigma[:, None]
        noise = hold.sd.to_numpy() if name.endswith("external") else ds[:, -1, None]
        obs_sd = np.sqrt(tau[:, None]**2 + noise**2 / hold.n.to_numpy())
        replicates.append(rng.normal(mu, obs_sd))
    samples = np.vstack(replicates)
    result = []
    groups = {"all": np.repeat(True, len(hold))}
    groups.update({g: hold.group == g for g in hold.group.unique()})
    for group, mask in groups.items():
        for stat, fun in (("mean", np.mean), ("variance", lambda a, axis: a.var(axis=axis, ddof=1))):
            sim = fun(samples[:, mask], axis=1)
            result.append(dict(group=group, games=mask.sum(), statistic=stat,
                               observed=fun(hold.y[mask].values, axis=0),
                               predictive_mean=sim.mean(), predictive_q025=np.quantile(sim,.025),
                               predictive_q975=np.quantile(sim,.975), coverage95=coverage[mask].mean()))
    pd.DataFrame(result).to_csv(ROOT / name / "holdout_ppc.csv", index=False)
    return coverage.mean()


def holdout_comparison():
    hold = pd.read_csv(ROOT / "M1b_holdout.csv")
    m1a = pd.read_csv("archive/outputs/P5/M1a_Model_Comparison/comparison_holdout_per_game.csv")
    for a, b in (("id", "id"), ("n", "n"), ("y", "observed_average")):
        np.testing.assert_array_equal(hold[a], m1a[b])
    assert hold.id.is_unique
    ll = {"M1a_Baseline": m1a.log_density_A, "M1a_Extended": m1a.log_density_Extended}
    cov = [m1a.covered95_A.mean(), m1a.covered95_Extended.mean()]
    for name in ("M1b_baseline", "M1b_external"):
        point = pd.read_csv(ROOT / name / "holdout_pointwise.csv")
        np.testing.assert_array_equal(point.id, hold.id)
        ll[name] = point.log_predictive_density
        cov.append(holdout_ppc(name, hold, point.predictive_cdf_at_observed.between(.025, .975)))
    pd.DataFrame({"model": list(ll), "games": len(hold), "scoring_draws": [1000,1000,6000,6000],
                  "ELPD": [z.sum() for z in ll.values()], "coverage95": cov}).to_csv(
                      ROOT / "holdout_comparison.csv", index=False)
    named = hold.group.isin(["seen_named", "unseen_named"])
    groups = np.where(named, hold.group + ":" + hold.designer_name.str.strip(), "anon:" + hold.id.astype(str))
    g = len(np.unique(groups))
    pairs = []
    for b, a in combinations(ll, 2):
        diff = ll[a] - ll[b]
        centered = (diff - diff.mean()).groupby(groups).sum()
        se = np.sqrt(g / (g-1) * (centered**2).sum())
        delta = diff.sum()
        pairs.append(dict(model_A=a, model_B=b, delta_ELPD_A_minus_B=delta,
                          cluster_SE=se, lower95=delta-1.96*se, upper95=delta+1.96*se, clusters=g))
    pd.DataFrame(pairs).to_csv(ROOT / "holdout_pairs.csv", index=False)


def compare_effects():
    previous = pd.read_csv("code/refit/previous_designer_effects.csv").set_index("model")
    rows = []
    for name in MODELS[:4]:
        new = pd.read_csv(ROOT / name / "parameters.csv").set_index("parameter").loc["multi_designer"]
        current = new[["lower95", "median", "upper95"]].values
        old = previous.loc[name, ["old_lower95","old_median","old_upper95"]].values
        if name.startswith("M1b"):
            scale = "rating points"
        else:
            current = np.exp(current)
            scale = "pre-truncation mean ratio"
            ds = np.vstack([draws_for_ppc(ROOT/name/f"chain_{i}.npz")[0] for i in range(1,5)])
            with tempfile.TemporaryDirectory() as tmp:
                file = Path(tmp)/"parameters.csv"
                np.savetxt(file, ds, delimiter=",")
                subprocess.run(["Rscript","code/refit/count_ppc.R",str(ROOT),name,str(file)],check=True)
        rows.append([name, scale, *old, *current])
    pd.DataFrame(rows, columns=["model","scale","old_lower95","old_median","old_upper95",
                                "new_lower95","new_median","new_upper95"]).to_csv(
                                    ROOT/"multi_designer_comparison.csv",index=False)


def main():
    for name in MODELS:
        check_inputs(name)
    rows = []
    for name in MODELS:
        row = pd.read_csv(ROOT / name / "summary.csv")
        point = ROOT / name / "waic_pointwise.csv"
        if point.exists():
            row["fraction_pointwise_p_waic_gt_0_4"] = (pd.read_csv(point).p_waic > .4).mean()
        rows.append(row)
    pd.concat(rows, ignore_index=True).to_csv(ROOT/"model_comparison.csv", index=False)
    holdout_comparison()
    compare_effects()


if __name__ == "__main__":
    with threadpool_limits(limits=1):
        main()
