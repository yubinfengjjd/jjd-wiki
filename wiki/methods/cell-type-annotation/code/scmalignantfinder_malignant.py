"""Native scMalignantFinder machine-learning malignant epithelial classifier.

Adapted from Li et al., JTM 2026 (PMC13508459, Fig 1G).
Loads scMalignantFinder.classifier directly so optional spatial/squidpy dependencies are not required.
"""
from __future__ import annotations

import importlib.util
import sys
import tempfile
from pathlib import Path

import anndata as ad
import numpy as np
import pandas as pd


def _load_smf_classifier():
    for p in sys.path:
        cand = Path(p) / "scMalignantFinder" / "classifier.py"
        if cand.exists():
            spec = importlib.util.spec_from_file_location("smf_classifier_direct", str(cand))
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            return mod
    raise ImportError("Missing required Python package: scMalignantFinder")


def run_scmalignantfinder(
    counts_df: pd.DataFrame,
    meta_df: pd.DataFrame,
    *,
    label_col: str = "malignancy_status",
    model_method: str = "LogisticRegression",
) -> pd.DataFrame:
    smf_mod = _load_smf_classifier()
    X = counts_df.to_numpy(dtype=np.float32).T  # cells x genes
    adata = ad.AnnData(X=X, obs=meta_df.copy(), var=pd.DataFrame(index=counts_df.index.astype(str)))
    adata.obs["Raw_annotation"] = adata.obs[label_col].astype(str).values
    with tempfile.TemporaryDirectory(prefix="smf_") as tmpd:
        td = Path(tmpd)
        train_h5 = td / "train.h5ad"
        feat_txt = td / "features.txt"
        adata.write_h5ad(train_h5)
        feat_txt.write_text("\n".join(adata.var_names.tolist()), encoding="utf-8")
        model = smf_mod.scMalignantFinder(
            test_input=adata.copy(),
            train_h5ad_path=str(train_h5),
            feature_path=str(feat_txt),
            model_method=model_method,
            norm_type=True,
            n_thread=1,
        )
        model.load()
        res_ad = model.predict()
    return pd.DataFrame({
        "cell_id": res_ad.obs_names.astype(str),
        "malignancy_probability": res_ad.obs["malignancy_probability"].to_numpy(dtype=float),
        "scMalignantFinder_prediction": res_ad.obs["scMalignantFinder_prediction"].astype(str).to_numpy(),
    })
