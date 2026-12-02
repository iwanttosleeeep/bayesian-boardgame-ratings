"""Read-only validation of the completed fits against their published data and summaries."""
from pathlib import Path
import hashlib
import tempfile
import numpy as np
import pandas as pd
from threadpoolctl import threadpool_limits
from fit import ROOT, MODELS, RatingModel, CountModel, input_record
from summarize import diagnostics, rating_check, count_check, score_rating, score_counts
import json


def verify(name):
    folder = ROOT/name
    assert input_record(name) == json.loads((folder/"inputs.json").read_text())
    rating = name.startswith("M1b")
    model = RatingModel(name) if rating else CountModel(name)
    if rating:
        continuous = {"log1p_n","log1p_age","log1p_play","minplayers","maxplayers_capped","minage"}
        terms = model.names[1:-2]
        expected_sd = np.array([1., *[.5 if term in continuous else .3 for term in terms]])
        np.testing.assert_allclose(model.precision, 1/expected_sd**2)
        np.testing.assert_array_equal(model.center, np.r_[6.4, np.zeros(len(terms))])
    chains = []
    for i in range(1, 5):
        with np.load(folder/f"chain_{i}.npz") as file:
            c = dict(file)
        assert c["seed"] == 610600+100*MODELS.index(name)+i
        assert c["burn"] == 500 and c["thin"] == 3 and len(c["draws"]) == 1500
        assert list(c["names"]) == model.names + (["s"] if rating and not model.external else [])
        assert np.isfinite(c["draws"]).all()
        x = c["draws"][0]
        if rating:
            assert c["designer_effects"].shape == (1500, model.J)
            assert np.isfinite(c["designer_effects"]).all()
            if not model.external:
                assert np.all((c["draws"][:,-1]>.5) & (c["draws"][:,-1]<(6 if model.upper6 else 3)))
            err = rating_check(model,x if model.external else x[:-1], None if model.external else x[-1])
        else:
            err = count_check(model,x)
            # Independent prior in physical units, including the log-r Jacobian.
            prior = -.5*((x[0]-np.log(np.median(model.y)))/2)**2
            k = model.X.shape[1]
            prior -= .5*np.square(x[1:k]/(2 if model.wide else 1)).sum()
            if model.nb:
                prior += (1 if model.wide else 2)*x[-1]-.1*np.exp(x[-1])
            np.testing.assert_allclose(model.evaluate(x), model.likelihood(x,pointwise=True).sum()+prior,rtol=0,atol=1e-5)
        assert err < 1e-6
        chains.append(c)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        diagnostics(model,name,chains,tmp)
        new,old = (pd.read_csv(f/"parameters.csv").set_index("parameter") for f in (tmp,folder))
        assert new.index.equals(old.index)
        np.testing.assert_allclose(new,old,rtol=1e-10,atol=1e-10)
        assert old.rhat.max()<1.01 and min(old.bulk_ess.min(),old.tail_ess.min())>400
        summary=pd.read_csv(folder/"summary.csv").iloc[0]
        for key,value in dict(train_games=len(model.y),chains=4,retained=6000,max_rhat=old.rhat.max(),
                min_bulk_ess=old.bulk_ess.min(),min_tail_ess=old.tail_ess.min()).items():
            np.testing.assert_allclose(summary[key],value)
        if name in MODELS[:4]:
            scores = score_rating(model,name,chains,tmp) if rating else score_counts(model,chains,tmp)
            for key,value in scores.items():
                np.testing.assert_allclose(summary[key],value,rtol=1e-10)
            for key in ("waic_pointwise.csv","holdout_pointwise.csv"):
                if (tmp/key).exists():
                    pd.testing.assert_frame_equal(pd.read_csv(tmp/key),pd.read_csv(folder/key),rtol=1e-10,atol=1e-10)
    print(name, "passed",flush=True)


if __name__ == "__main__":
    for line in (ROOT/"checksums.sha256").read_text().splitlines():
        expected, path = line.split("  ",1)
        with (ROOT/path).open("rb") as f:
            assert hashlib.file_digest(f,"sha256").hexdigest() == expected, path
    with threadpool_limits(limits=1):
        for name in MODELS:
            verify(name)
