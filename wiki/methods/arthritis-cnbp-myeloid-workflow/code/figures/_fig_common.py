"""Paper #4 (pmc13169754) common plotting helpers, palette loader, and data integrity assertions."""
from __future__ import annotations

import json
from pathlib import Path
import numpy as np
import pandas as pd

PALETTE_PATH = Path("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/palette.json")


def load_paper4_palette(path: Path = PALETTE_PATH) -> dict:
    if not path.is_file():
        raise FileNotFoundError(f"Palette file not found: {path}")
    return json.loads(path.read_text(encoding="utf-8"))


def assert_heatmap_nonzero_variance(df: pd.DataFrame, label: str = "heatmap", min_var: float = 1e-10) -> None:
    if df.empty or df.shape[1] == 0:
        raise ValueError(f"[{label}] Empty dataframe {df.shape}")
    arr = df.to_numpy(dtype=float)
    if not np.all(np.isfinite(arr)):
        raise ValueError(f"[{label}] Non-finite values (NaN/Inf) found in heatmap matrix")
    row_vars = np.var(arr, axis=1, ddof=1 if arr.shape[1] > 1 else 0)
    bad_idx = np.where(row_vars <= min_var)[0]
    if len(bad_idx) > 0:
        bad_names = [str(df.index[i]) for i in bad_idx[:10]]
        raise ValueError(f"[{label}] Zero/constant variance rows ({len(bad_idx)}): {bad_names}")


def assert_no_flat_violin(
    df: pd.DataFrame, group_col: str, value_col: str, label: str = "violin", min_nonzero_groups: int = 1
) -> None:
    for col in (group_col, value_col):
        if col not in df.columns:
            raise ValueError(f"[{label}] Missing required column '{col}'")
    vals = pd.to_numeric(df[value_col], errors="coerce").dropna()
    if vals.empty or float(vals.var()) <= 1e-12:
        raise ValueError(f"[{label}] Value column '{value_col}' is entirely constant/zero")
    grp_vars = df.groupby(group_col)[value_col].var()
    nonzero = int((grp_vars > 1e-12).sum())
    if nonzero < min_nonzero_groups:
        raise ValueError(f"[{label}] Fewer than {min_nonzero_groups} groups have non-zero variance in '{value_col}'")


def assert_series_distinct(series_map: dict[str, np.ndarray | list], label: str = "multi_series", tol: float = 1e-10) -> None:
    keys = list(series_map.keys())
    for i in range(len(keys)):
        for j in range(i + 1, len(keys)):
            a = np.asarray(series_map[keys[i]], dtype=float)
            b = np.asarray(series_map[keys[j]], dtype=float)
            if a.shape == b.shape and a.size > 0 and np.allclose(a, b, atol=tol, rtol=0.0, equal_nan=True):
                raise ValueError(f"[{label}] Duplicate/identical series detected: '{keys[i]}' == '{keys[j]}'")
