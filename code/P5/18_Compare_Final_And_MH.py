"""Compare the final P3/P4 exports with the saved independent MH cross-check."""
from pathlib import Path
import subprocess

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
MH = ROOT / "outputs/designer_correction"
P4 = ROOT / "outputs/P4"
P5 = ROOT / "outputs/P5"


def compare_parameters(final, mh, model, sampler):
    """Join population coefficients and scales by their term names."""
    assert final.index.is_unique and mh.index.is_unique
    assert set(final.index) == set(mh.index), model
    columns = ["mean", "lower95", "median", "upper95"]
    tab = final[columns].join(mh[columns], lsuffix="_final", rsuffix="_mh")
    tab["mean_final_minus_mh"] = tab.mean_final - tab.mean_mh
    tab.insert(0, "final_sampler", sampler)
    tab.insert(0, "model", model)
    return tab.rename_axis("term").reset_index()


def diagnostics(final, historical, bulk, tail):
    return {
        "max_rhat_final": final.rhat.max(), "max_rhat_mh": historical.rhat.max(),
        "min_bulk_ess_final": final[bulk].min(), "min_bulk_ess_mh": historical.bulk_ess.min(),
        "min_tail_ess_final": final[tail].min(), "min_tail_ess_mh": historical.tail_ess.min(),
    }


def main():
    mh_summary = pd.read_csv(MH / "model_comparison.csv").set_index("model")
    waic = pd.read_csv(P5 / "WAIC_Comparison_6416/WAIC_six_model_summary.csv").set_index("model")
    holdout = pd.read_csv(P5 / "Holdout_Comparison_3209/holdout_six_model_summary.csv").set_index("model")
    holdout_groups = pd.read_csv(P5 / "Holdout_Comparison_3209/holdout_six_model_by_designer.csv")
    holdout_groups = holdout_groups.set_index(["model", "designer_group"])
    p3_inputs = pd.read_csv(ROOT / "outputs/P3/M2_model_data.csv")
    mh_p3_inputs = pd.read_csv(MH / "outputs/P3/M2_model_data.csv")
    pd.testing.assert_frame_equal(p3_inputs, mh_p3_inputs, check_exact=False, atol=2e-12, rtol=0)

    parameters = []
    models = []
    holdout_comparison = []
    jags_runs = {
        "M1b_baseline": ("ExternalSD_6416/matched_baseline", "M1b_Baseline"),
        "M1b_external": ("ExternalSD_6416/external_sd", "M1b_ExternalSD"),
        "M1b_full_baseline": ("baseline_development", None),
        "M1b_full_upper6": ("sensitivity_s_upper6", None),
    }
    for model, (directory, comparison_label) in jags_runs.items():
        run = P4 / directory
        final = pd.read_csv(run / "diagnostics.csv")
        mh = pd.read_csv(MH / model / "parameters.csv")
        design = pd.read_csv(run / "design_columns.csv").term
        terms = {f"beta[{i}]": term for i, term in enumerate(design, 1)}
        fit_ids = pd.read_csv(run / "train_game_ids.csv")
        mh_ids = pd.read_csv(MH / ("M1b_train.csv" if comparison_label else "M1b_full_train.csv"))
        pd.testing.assert_series_equal(fit_ids.id, mh_ids.id)
        pd.testing.assert_series_equal(fit_ids.known, mh_ids.known)
        named = fit_ids.known == 1
        final_names = pd.read_csv(run / "designer_mapping.csv").set_index("designer_index").designer_name
        mh_mapping = "M1b_designers.csv" if comparison_label else "M1b_full_designers.csv"
        mh_names = pd.read_csv(MH / mh_mapping).set_index("index").name
        np.testing.assert_array_equal(fit_ids.loc[named, "designer_index"].map(final_names),
                                      mh_ids.loc[named, "designer"].map(mh_names))
        final_terms = final.loc[
            ~final.parameter.str.startswith("u[") & ~final.parameter.isin(["total_latent_sd", "pseudo_votes"])
        ].copy()
        final_terms["term"] = final_terms.parameter.replace(terms)
        mh_terms = mh[~mh.parameter.str.startswith("u[")].set_index("parameter")
        parameters.append(compare_parameters(final_terms.set_index("term"), mh_terms, model, "JAGS"))

        mh_row = mh_summary.loc[model]
        chains = pd.read_csv(run / "chain_configuration.csv")
        row = {
            "model": model, "final_sampler": "JAGS", "training_games": len(fit_ids),
            "retained_final": chains.retained.sum(), "retained_mh": mh_row.retained,
            **diagnostics(final, mh, "ess_bulk", "ess_tail"),
        }
        if comparison_label:
            assert waic.loc[comparison_label, "sampler"] == "JAGS"
            assert mh_row.train_games == len(fit_ids)
            row.update(waic_final=waic.loc[comparison_label, "WAIC"], waic_mh=mh_row.waic,
                       waic_draws_final=waic.loc[comparison_label, "posterior_draws"],
                       waic_draws_mh=mh_row.waic_draws)
            hold_dir = P4 / "Holdout_3209" / run.name
            pred = pd.read_csv(hold_dir / "holdout_game_predictions.csv")
            mh_pred = pd.read_csv(MH / model / "holdout_pointwise.csv")
            pd.testing.assert_series_equal(pred.id, mh_pred.id)
            pd.testing.assert_series_equal(pred.designer_group, mh_pred.group, check_names=False)
            pd.testing.assert_series_equal(pred.designer_name, mh_pred.designer_name)
            assert len(pred) == mh_row.holdout_games
            np.testing.assert_allclose(mh_pred.log_predictive_density.sum(), mh_row.holdout_elpd)
            for group in ["all", *sorted(mh_pred.group.unique())]:
                subset = mh_pred if group == "all" else mh_pred[mh_pred.group == group]
                main_summary = (holdout.loc[comparison_label] if group == "all"
                                else holdout_groups.loc[(comparison_label, group)])
                assert main_summary.games == len(subset)
                elpd_mh = subset.log_predictive_density.sum()
                holdout_comparison.append({
                    "model": model, "designer_group": group, "games": len(subset),
                    "posterior_draws_final": int(main_summary.posterior_draws),
                    "posterior_draws_mh": int(mh_row.retained),
                    "ELPD_final": main_summary.ELPD, "ELPD_mh": elpd_mh,
                    "ELPD_final_minus_mh": main_summary.ELPD - elpd_mh,
                    "coverage_95_final": main_summary.coverage_95,
                    "coverage_95_mh": subset.predictive_cdf_at_observed.between(.025, .975).mean(),
                    "mean_interval_width_final": main_summary.mean_interval_width,
                })
        models.append(row)

    p3_waic = pd.read_csv(ROOT / "tables/P3/M2_WAIC.csv").set_index("model")
    for family in ("Poisson", "NB", "NB_wide"):
        model = f"M2_{family}"
        sampler, retained = subprocess.check_output([
            "Rscript", "-e",
            'p <- readRDS(commandArgs(TRUE)[1]); '
            'cat(if (is.null(p$run$implementation)) p$run$engine else p$run$implementation, '
            'nrow(p$draws), sep="\n")',
            str(ROOT / "outputs/P3" / f"{model}_posterior.rds"),
        ], text=True).splitlines()
        retained = int(retained)
        assert sampler == ("Random-walk Metropolis" if family == "NB_wide" else "Preconditioned MALA")
        final = pd.read_csv(ROOT / "tables/P3" / f"{model}_posterior_summary.csv")
        mh = pd.read_csv(MH / model / "parameters.csv")
        final["term"] = final.term.replace({"Intercept": "alpha", "NB dispersion": "r"})
        final_terms = final.set_index("term").rename(columns={
            "posterior_mean": "mean", "q025": "lower95", "q975": "upper95",
        })
        parameters.append(compare_parameters(final_terms, mh.set_index("parameter"), model, sampler))
        mh_row = mh_summary.loc[model]
        assert mh_row.train_games == len(p3_inputs)
        row = {
            "model": model, "final_sampler": sampler, "training_games": len(p3_inputs),
            "retained_final": retained,
            "retained_mh": mh_row.retained,
            **diagnostics(final, mh, "bulk_ess", "tail_ess"),
        }
        if family in p3_waic.index:
            assert retained == p3_waic.loc[family, "posterior_draws"]
            row.update(waic_final=p3_waic.loc[family, "waic"], waic_mh=mh_row.waic,
                       waic_draws_final=p3_waic.loc[family, "posterior_draws"],
                       waic_draws_mh=mh_row.waic_draws)
        models.append(row)

    final_shrinkage = pd.read_csv(P4 / "ExternalSD_6416/comparison/grouped_shrinkage.csv")
    mh_shrinkage = pd.read_csv(MH / "grouped_shrinkage.csv")
    common = list(mh_shrinkage.columns)
    shrinkage = final_shrinkage[common].merge(
        mh_shrinkage, on=["group", "games"], suffixes=("_final", "_mh"), validate="one_to_one",
    )
    assert len(shrinkage) == len(final_shrinkage) == len(mh_shrinkage)
    pd.concat(parameters, ignore_index=True).to_csv(MH / "final_vs_mh_parameters.csv", index=False)
    scores = pd.DataFrame(models)
    scores["waic_final_minus_mh"] = scores.waic_final - scores.waic_mh
    integer_fields = ["training_games", "retained_final", "retained_mh", "waic_draws_final", "waic_draws_mh"]
    scores[integer_fields] = scores[integer_fields].astype("Int64")
    scores.to_csv(MH / "final_vs_mh_models.csv", index=False)
    pd.DataFrame(holdout_comparison).to_csv(MH / "final_vs_mh_holdout.csv", index=False)
    shrinkage.to_csv(MH / "final_vs_mh_shrinkage.csv", index=False)


if __name__ == "__main__":
    main()
