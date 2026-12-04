"""Native SpottedPy hotspot/coldspot creation and hotspot-distance wrapper.

This module calls the installed ``spottedpy`` package directly.  It deliberately rejects
``empty_hotspot_default_to_max_distance=True`` because silently filling absent hotspots with
slide-maximum distances can manufacture significant-looking proximity.

Three-layer governance compliant:
- Production defaults in signature (`permutation=999`, `neighbours_parameters=8`, `p_value=0.05`)
- Optional `include_coldspots` (hot + cold spot distance evaluation) and `bidirectional`
  (primary->comparison & comparison->primary) modes with explicit `primary_index` spot key preservation
- Complete `params_used` receipt with package versions and hotspot/coldspot counts.
"""
from __future__ import annotations

import importlib.metadata
import math
from typing import Iterable

import anndata
import numpy as np
import pandas as pd
import spottedpy


def _as_list(value: str | Iterable[str], name: str) -> list[str]:
    if isinstance(value, str):
        values = [value]
    else:
        try:
            values = list(value)
        except TypeError as exc:
            raise ValueError(f"{name} must be a column name or a non-empty iterable of column names") from exc
    if not values or any(not isinstance(item, str) or not item for item in values):
        raise ValueError(f"{name} must contain at least one non-empty column name")
    return values


def _pkg_version(pkg_name: str, mod=None) -> str:
    try:
        return importlib.metadata.version(pkg_name)
    except importlib.metadata.PackageNotFoundError:
        if mod is not None:
            v = getattr(mod, "__version__", None)
            if isinstance(v, str) and v and v != "N/A":
                return v
        return "unknown"


def _expand_domain_vars(variables: list[str], obs_columns: pd.Index, include_coldspots: bool) -> list[str]:
    expanded: list[str] = []
    for col in variables:
        hot_col = f"{col}_hot"
        if hot_col not in obs_columns:
            raise ValueError(f"Expected hotspot column {hot_col!r} absent from adata.obs after spottedpy.create_hotspots")
        expanded.append(hot_col)
        if include_coldspots:
            cold_col = f"{col}_cold"
            if cold_col not in obs_columns:
                raise ValueError(f"include_coldspots=True requested but {cold_col!r} absent from adata.obs")
            expanded.append(cold_col)
    return expanded


def _ensure_primary_index(df: pd.DataFrame, direction: str | None = None) -> pd.DataFrame:
    out = df.copy()
    if "primary_index" not in out.columns:
        out["primary_index"] = out.index.astype(str)
    else:
        out["primary_index"] = out["primary_index"].astype(str)
    out = out.reset_index(drop=True)
    if direction is not None:
        out["direction"] = direction
    return out


def run_spottedpy_native_hotspot(
    adata,
    primary_variables,
    comparison_variables=None,
    neighbours_parameters: int = 8,
    p_value: float = 0.05,
    relative_to_batch: bool = True,
    hotspot_number: bool = True,
    split_by_slide_in_batch: bool = True,
    empty_hotspot_default_to_max_distance: bool = False,
    permutation: int = 999,
    seed_number: int = 100,
    batch_col: str = "batch",
    include_coldspots: bool = False,
    bidirectional: bool = False,
) -> dict:
    if empty_hotspot_default_to_max_distance is True:
        raise ValueError(
            "empty_hotspot_default_to_max_distance=True is forbidden: empty hotspots must not be imputed as maximum-distance evidence"
        )
    if isinstance(neighbours_parameters, bool) or int(neighbours_parameters) != neighbours_parameters or int(neighbours_parameters) < 1:
        raise ValueError("neighbours_parameters must be an integer >= 1")
    if isinstance(p_value, bool) or not isinstance(p_value, (int, float)) or not math.isfinite(float(p_value)) or not (0 < float(p_value) <= 1):
        raise ValueError("p_value must be in the interval (0, 1]")
    if isinstance(permutation, bool) or int(permutation) != permutation or int(permutation) < 1:
        raise ValueError("permutation must be an integer >= 1")
    if isinstance(seed_number, bool) or int(seed_number) != seed_number or int(seed_number) < 0:
        raise ValueError("seed_number must be a non-negative integer")
    for name, value in [
        ("relative_to_batch", relative_to_batch),
        ("hotspot_number", hotspot_number),
        ("split_by_slide_in_batch", split_by_slide_in_batch),
        ("empty_hotspot_default_to_max_distance", empty_hotspot_default_to_max_distance),
        ("include_coldspots", include_coldspots),
        ("bidirectional", bidirectional),
    ]:
        if not isinstance(value, bool):
            raise ValueError(f"{name} must be boolean")
    if not isinstance(batch_col, str) or not batch_col:
        raise ValueError("batch_col must be a non-empty obs column name")

    primary = _as_list(primary_variables, "primary_variables")
    comparison = primary.copy() if comparison_variables is None else _as_list(comparison_variables, "comparison_variables")

    adata_out = adata.copy()
    if batch_col not in adata_out.obs.columns:
        raise ValueError(f"batch_col {batch_col!r} is absent from adata.obs")
    raw_batch = adata_out.obs[batch_col]
    if raw_batch.isna().any():
        raise ValueError(f"batch_col {batch_col!r} contains missing values (NaN/None); clean batch labels explicitly before hotspot analysis")
    batch_str = raw_batch.astype(str)
    if batch_str.str.strip().eq("").any():
        raise ValueError(f"batch_col {batch_col!r} contains empty string values; clean batch labels explicitly before hotspot analysis")
    adata_out.obs["batch"] = batch_str

    for required in ("array_row", "array_col"):
        if required not in adata_out.obs.columns:
            raise ValueError(f"native spottedpy.calculateDistances requires adata.obs[{required!r}]")
        coord_s = adata_out.obs[required]
        if coord_s.isna().any():
            raise ValueError(f"coordinate column {required!r} contains missing values (NaN/None)")
        try:
            coord_vals = pd.to_numeric(coord_s, errors="raise").to_numpy(dtype=float)
        except (ValueError, TypeError) as exc:
            raise ValueError(f"coordinate column {required!r} must be numeric") from exc
        if not np.isfinite(coord_vals).all():
            raise ValueError(f"coordinate column {required!r} contains non-finite values (NaN/Inf)")

    all_vars = list(dict.fromkeys([*primary, *comparison]))
    missing = [col for col in all_vars if col not in adata_out.obs.columns]
    if missing:
        raise ValueError(f"score columns absent from adata.obs: {missing}")
    for col in all_vars:
        s = adata_out.obs[col]
        if s.isna().any():
            raise ValueError(f"score column {col!r} contains missing values (NaN/None)")
        try:
            vals = pd.to_numeric(s, errors="raise").to_numpy(dtype=float)
        except (ValueError, TypeError) as exc:
            raise ValueError(f"score column {col!r} must be numeric") from exc
        if not np.isfinite(vals).all():
            raise ValueError(f"score column {col!r} contains non-finite values (NaN/Inf)")

    for col in all_vars:
        adata_out = spottedpy.create_hotspots(
            adata_out,
            column_name=col,
            neighbours_parameters=int(neighbours_parameters),
            p_value=float(p_value),
            relative_to_batch=relative_to_batch,
            number_hotspots=hotspot_number,
            permutation=int(permutation),
            seed_number=int(seed_number),
        )

    primary_dom = _expand_domain_vars(primary, adata_out.obs.columns, include_coldspots)
    comparison_dom = _expand_domain_vars(comparison, adata_out.obs.columns, include_coldspots)

    dist_fwd = spottedpy.calculateDistances(
        adata_out,
        primary_variables=primary_dom,
        comparison_variables=comparison_dom,
        split_by_slide_in_batch=split_by_slide_in_batch,
        empty_hotspot_default_to_max_distance=False,
        hotspot_number=hotspot_number,
    )
    if bidirectional:
        dist_fwd_df = _ensure_primary_index(dist_fwd, direction="primary_to_comparison")
        dist_rev = spottedpy.calculateDistances(
            adata_out,
            primary_variables=comparison_dom,
            comparison_variables=primary_dom,
            split_by_slide_in_batch=split_by_slide_in_batch,
            empty_hotspot_default_to_max_distance=False,
            hotspot_number=hotspot_number,
        )
        dist_rev_df = _ensure_primary_index(dist_rev, direction="comparison_to_primary")
        distances = pd.concat([dist_fwd_df, dist_rev_df], ignore_index=True)
    else:
        distances = _ensure_primary_index(dist_fwd, direction=None)

    hotspot_counts = {
        f"{col}_hot": int(adata_out.obs[f"{col}_hot"].notna().sum())
        for col in all_vars
        if f"{col}_hot" in adata_out.obs.columns
    }
    coldspot_counts = {
        f"{col}_cold": int(adata_out.obs[f"{col}_cold"].notna().sum())
        for col in all_vars
        if f"{col}_cold" in adata_out.obs.columns
    }

    return {
        "adata": adata_out,
        "distances": distances,
        "params_used": {
            "primary_variables": primary,
            "comparison_variables": comparison,
            "primary_domain_variables": primary_dom,
            "comparison_domain_variables": comparison_dom,
            "neighbours_parameters": int(neighbours_parameters),
            "p_value": float(p_value),
            "relative_to_batch": relative_to_batch,
            "hotspot_number": hotspot_number,
            "split_by_slide_in_batch": split_by_slide_in_batch,
            "empty_hotspot_default_to_max_distance": empty_hotspot_default_to_max_distance,
            "include_coldspots": include_coldspots,
            "bidirectional": bidirectional,
            "permutation": int(permutation),
            "seed_number": int(seed_number),
            "batch_col": batch_col,
            "n_obs": int(adata_out.n_obs),
            "n_batches": int(adata_out.obs["batch"].nunique()),
            "n_distance_rows": int(len(distances)),
            "primary_index_preserved": "primary_index" in distances.columns,
            "hotspot_counts": hotspot_counts,
            "coldspot_counts": coldspot_counts,
            "spottedpy_version": _pkg_version("spottedpy", spottedpy),
            "anndata_version": _pkg_version("anndata", anndata),
            "pandas_version": pd.__version__,
            "estimator": "native SpottedPy create_hotspots/calculateDistances",
        },
    }
