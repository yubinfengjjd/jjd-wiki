"""Native SpottedPy hotspot creation and hotspot-distance wrapper.

This module calls the installed ``spottedpy`` package directly.  It deliberately rejects
``empty_hotspot_default_to_max_distance=True`` because silently filling absent hotspots with
slide-maximum distances can manufacture significant-looking proximity.
"""
from __future__ import annotations

import math
from typing import Iterable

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
) -> dict:
    if empty_hotspot_default_to_max_distance is True:
        raise ValueError(
            "empty_hotspot_default_to_max_distance=True is forbidden: empty hotspots must not be imputed as maximum-distance evidence"
        )
    if int(neighbours_parameters) != neighbours_parameters or int(neighbours_parameters) < 1:
        raise ValueError("neighbours_parameters must be an integer >= 1")
    if not isinstance(p_value, (int, float)) or not math.isfinite(float(p_value)) or not (0 < float(p_value) <= 1):
        raise ValueError("p_value must be in the interval (0, 1]")
    if int(permutation) != permutation or int(permutation) < 1:
        raise ValueError("permutation must be an integer >= 1")
    if int(seed_number) != seed_number or int(seed_number) < 0:
        raise ValueError("seed_number must be a non-negative integer")
    for name, value in [
        ("relative_to_batch", relative_to_batch),
        ("hotspot_number", hotspot_number),
        ("split_by_slide_in_batch", split_by_slide_in_batch),
        ("empty_hotspot_default_to_max_distance", empty_hotspot_default_to_max_distance),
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
    if batch_col != "batch":
        adata_out.obs["batch"] = adata_out.obs[batch_col].astype(str)
    else:
        adata_out.obs["batch"] = adata_out.obs["batch"].astype(str)
    for required in ("array_row", "array_col"):
        if required not in adata_out.obs.columns:
            raise ValueError(f"native spottedpy.calculateDistances requires adata.obs[{required!r}]")
    missing = [col for col in dict.fromkeys([*primary, *comparison]) if col not in adata_out.obs.columns]
    if missing:
        raise ValueError(f"score columns absent from adata.obs: {missing}")

    for col in dict.fromkeys([*primary, *comparison]):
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

    primary_hot = [f"{col}_hot" for col in primary]
    comparison_hot = [f"{col}_hot" for col in comparison]
    distances = spottedpy.calculateDistances(
        adata_out,
        primary_variables=primary_hot,
        comparison_variables=comparison_hot,
        split_by_slide_in_batch=split_by_slide_in_batch,
        empty_hotspot_default_to_max_distance=False,
        hotspot_number=hotspot_number,
    )

    return {
        "adata": adata_out,
        "distances": distances,
        "params_used": {
            "primary_variables": primary,
            "comparison_variables": comparison,
            "neighbours_parameters": int(neighbours_parameters),
            "p_value": float(p_value),
            "relative_to_batch": relative_to_batch,
            "hotspot_number": hotspot_number,
            "split_by_slide_in_batch": split_by_slide_in_batch,
            "empty_hotspot_default_to_max_distance": empty_hotspot_default_to_max_distance,
            "permutation": int(permutation),
            "seed_number": int(seed_number),
            "batch_col": batch_col,
            "estimator": "native SpottedPy create_hotspots/calculateDistances",
        },
    }
