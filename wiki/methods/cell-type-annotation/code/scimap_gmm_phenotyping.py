"""Per-image GMM gating (0-1 piecewise rescaling) and hierarchical rule-based CyCIF phenotyping.

Adapted from MIT-licensed scimap (preprocessing/rescale.py, tools/phenotype_cells.py) as used in
Nirmal et al., Cancer Discovery 2022 (PMC9167783).
Three-layer governance compliant: exposed clip_percentiles & strict_markers guard, pre-astype(str)
image/cell_id validation, finite marker-value checks, explicit missing_rule_markers & zero_variance_gates
auditing, and complete params_used receipt.
"""
from __future__ import annotations

import math

import numpy as np
import pandas as pd
import sklearn
from sklearn.mixture import GaussianMixture
from sklearn.preprocessing import MinMaxScaler


def run_scimap_gmm_phenotyping(
    expr_df: pd.DataFrame,
    rules_df: pd.DataFrame,
    *,
    cell_id_col: str | None = "cell_uid",
    image_col: str = "imageid",
    gate: float = 0.5,
    gmm_components: int = 2,
    clip_percentiles: tuple[float, float] = (0.01, 99.99),
    strict_markers: bool = True,
    random_state: int = 42,
) -> dict:
    """Fit per-image GMM gates, piecewise scale markers to [0, 1], and assign hierarchical phenotypes."""
    if not isinstance(expr_df, pd.DataFrame) or len(expr_df) == 0:
        raise ValueError("expr_df must be a non-empty DataFrame")
    if not isinstance(rules_df, pd.DataFrame) or len(rules_df) == 0 or rules_df.shape[1] < 3:
        raise ValueError("rules_df must be a non-empty DataFrame with >= 3 columns (parent, phenotype, markers...)")
    if image_col not in expr_df.columns:
        raise ValueError(f"Missing image_col: {image_col}")
    if isinstance(gate, bool) or not isinstance(gate, (int, float)) or not math.isfinite(float(gate)) or not (0.0 < float(gate) < 1.0):
        raise ValueError("gate must be a finite float in (0, 1)")
    gate = float(gate)
    if isinstance(gmm_components, bool) or not isinstance(gmm_components, (int, np.integer)) or int(gmm_components) < 2:
        raise ValueError("gmm_components must be an integer >= 2")
    gmm_components = int(gmm_components)
    if (
        not isinstance(clip_percentiles, (tuple, list))
        or len(clip_percentiles) != 2
        or any(isinstance(v, bool) or not isinstance(v, (int, float)) or not math.isfinite(float(v)) for v in clip_percentiles)
    ):
        raise ValueError("clip_percentiles must be a 2-tuple of finite floats (lo, hi)")
    clip_lo, clip_hi = float(clip_percentiles[0]), float(clip_percentiles[1])
    if not (0.0 <= clip_lo < clip_hi <= 100.0):
        raise ValueError(f"clip_percentiles must satisfy 0 <= lo < hi <= 100, got ({clip_lo}, {clip_hi})")
    if not isinstance(strict_markers, bool):
        raise ValueError("strict_markers must be boolean")

    # Pre-astype(str) image_col & cell_id_col validation
    img_raw = expr_df[image_col]
    if img_raw.isna().any() or img_raw.astype(str).str.strip().eq("").any():
        raise ValueError(f"image_col {image_col!r} contains missing or blank values")

    df = expr_df.reset_index(drop=True).copy()
    if cell_id_col is None:
        id_col_out = "cell_id"
        df[id_col_out] = [f"cell_{i}" for i in range(len(df))]
        cell_id_source = "auto_generated"
    else:
        if not isinstance(cell_id_col, str) or not cell_id_col.strip():
            raise ValueError("cell_id_col must be None or a non-empty column name")
        if cell_id_col not in df.columns:
            raise ValueError(
                f"Declared cell_id_col {cell_id_col!r} is absent from expr_df; refusing silent auto-generation "
                "(pass cell_id_col=None explicitly to auto-generate sequential IDs)"
            )
        cid_raw = df[cell_id_col]
        if cid_raw.isna().any() or cid_raw.astype(str).str.strip().eq("").any():
            raise ValueError(f"cell_id_col {cell_id_col!r} contains missing or blank values")
        if cid_raw.astype(str).duplicated().any():
            raise ValueError(f"cell_id_col {cell_id_col!r} contains duplicate cell IDs")
        df[cell_id_col] = cid_raw.astype(str)
        id_col_out = cell_id_col
        cell_id_source = f"column:{cell_id_col}"

    declared_rule_markers = [str(c) for c in rules_df.columns[2:]]
    missing_rule_markers = [c for c in declared_rule_markers if c not in df.columns]
    if strict_markers and missing_rule_markers:
        raise ValueError(
            f"rules_df references marker(s) absent from expr_df (strict_markers=True): {missing_rule_markers}"
        )
    rule_markers = [c for c in declared_rule_markers if c in df.columns]
    if not rule_markers:
        raise ValueError("No overlapping marker columns between expr_df and rules_df")

    # Validate marker columns are numeric and finite before log1p/GMM
    for mk in rule_markers:
        s_mk = df[mk]
        if s_mk.isna().any():
            raise ValueError(f"Marker column {mk!r} contains missing values (NaN/None)")
        try:
            vals = pd.to_numeric(s_mk, errors="raise").to_numpy(dtype=float)
        except (ValueError, TypeError) as exc:
            raise ValueError(f"Marker column {mk!r} must be numeric") from exc
        if not np.isfinite(vals).all():
            raise ValueError(f"Marker column {mk!r} contains non-finite values (NaN/Inf)")

    df[image_col] = df[image_col].astype(str)
    images = df[image_col].unique().tolist()
    gates_table = pd.DataFrame(index=rule_markers, columns=images, dtype=float)
    zero_variance_gates: list[str] = []
    scaled_parts = []

    for img in images:
        idx = df.index[df[image_col] == img]
        sub_raw = np.log1p(np.clip(df.loc[idx, rule_markers].to_numpy(dtype=float), 0.0, None))
        sub = pd.DataFrame(sub_raw, index=idx, columns=rule_markers)
        scaled_sub = pd.DataFrame(index=idx, columns=rule_markers, dtype=float)

        for mk in rule_markers:
            s = sub[mk]
            lo, hi = np.percentile(s, clip_lo), np.percentile(s, clip_hi)
            clipped = s.clip(lower=lo, upper=hi).to_numpy().reshape(-1, 1)
            if np.std(clipped) < 1e-9 or len(clipped) < gmm_components:
                g_val = float(s.max())
                zero_variance_gates.append(f"{img}:{mk}")
            else:
                gmm = GaussianMixture(
                    n_components=gmm_components,
                    random_state=int(random_state),
                ).fit(clipped)
                means = np.sort(gmm.means_.flatten())
                g_val = float(np.mean([means[-2], means[-1]]))
            gates_table.loc[mk, img] = round(g_val, 5)

            s_sorted = s.sort_values()
            if (s_sorted == 0).all() or np.ptp(s_sorted.to_numpy()) == 0.0:
                scaled_sub[mk] = 0.0
                continue
            closest_pos = int(np.abs(s.to_numpy() - g_val).argmin())
            closest_val = s.to_numpy()[closest_pos]
            gate_cell = s_sorted.index[s_sorted == closest_val][0]

            low = s_sorted.loc[:gate_cell]
            high = s_sorted.loc[gate_cell:]
            l_sc = pd.Series(
                MinMaxScaler(feature_range=(0.0, 0.5)).fit_transform(low.to_numpy().reshape(-1, 1)).ravel(),
                index=low.index,
            )
            h_sc = pd.Series(
                MinMaxScaler(feature_range=(0.5, 1.0)).fit_transform(high.to_numpy().reshape(-1, 1)).ravel(),
                index=high.index,
            )
            comb = pd.concat([l_sc, h_sc])
            comb = comb.loc[~comb.index.duplicated(keep="first")].reindex(idx)
            scaled_sub[mk] = comb.values

        scaled_parts.append(scaled_sub)

    scaled_df = pd.concat(scaled_parts, axis=0).reindex(df.index)
    marker_set = set(scaled_df.columns)

    def _run_group(sub_data: pd.DataFrame, group_name: str) -> pd.Series:
        rules = rules_df[rules_df.iloc[:, 0] == group_name]
        parsed = {}
        for _, row in rules.iterrows():
            cell_name = str(row.iloc[1]).strip()
            spec = {"pos": [], "neg": [], "anypos": [], "anyneg": [], "allpos": [], "allneg": []}
            for col in rules.columns[2:]:
                if col not in marker_set:
                    continue
                val = row[col]
                if isinstance(val, str):
                    vnorm = val.strip().lower()
                    if vnorm in spec:
                        spec[vnorm].append(col)
            parsed[cell_name] = spec

        scores = {}
        pos_fails = {}
        neg_fails = {}
        for cell_name, p in parsed.items():
            n_non_empty = 0
            total = np.zeros(len(sub_data), dtype=float)
            if p["pos"]:
                total += sub_data[p["pos"]].mean(axis=1).to_numpy()
                n_non_empty += 1
                if len(p["pos"]) > 1:
                    pos_fails[cell_name] = (sub_data[p["pos"]] < gate).any(axis=1).to_numpy()
            if p["neg"]:
                total += (1.0 - sub_data[p["neg"]]).mean(axis=1).to_numpy()
                n_non_empty += 1
                if len(p["neg"]) > 1:
                    neg_fails[cell_name] = (sub_data[p["neg"]] > gate).any(axis=1).to_numpy()
            if p["anypos"]:
                total += sub_data[p["anypos"]].max(axis=1).to_numpy()
                n_non_empty += 1
            if p["anyneg"]:
                total += (1.0 - sub_data[p["anyneg"]]).max(axis=1).to_numpy()
                n_non_empty += 1
            if p["allpos"]:
                ap = sub_data[p["allpos"]].copy()
                sc = ap.max(axis=1).to_numpy()
                sc[(ap < gate).any(axis=1).to_numpy()] = 0.0
                total += sc + 0.01
                n_non_empty += 1
            if p["allneg"]:
                an = 1.0 - sub_data[p["allneg"]]
                sc = an.max(axis=1).to_numpy()
                sc[(an < gate).any(axis=1).to_numpy()] = 0.0
                total += sc + 0.01
                n_non_empty += 1
            scores[cell_name] = total / max(n_non_empty, 1)

        score_df = pd.DataFrame(scores, index=sub_data.index)
        rest_name = f"{group_name}-rest"
        score_df[rest_name] = (score_df < gate).all(axis=1).astype(float)
        labels = score_df.idxmax(axis=1)
        for cell_name, fail_arr in pos_fails.items():
            labels.loc[(labels == cell_name) & fail_arr] = f"likely-{cell_name}"
        for cell_name, fail_arr in neg_fails.items():
            labels.loc[(labels == cell_name) & fail_arr] = f"likely-{cell_name}"
        return labels

    pheno_table = pd.DataFrame(index=scaled_df.index)
    for grp in rules_df.iloc[:, 0].dropna().unique():
        grp_name = str(grp).strip()
        if pheno_table.empty:
            pheno_table[grp_name] = _run_group(scaled_df, grp_name)
        else:
            match_cols = [c for c in pheno_table.columns if pheno_table[c].eq(grp_name).any()]
            if not match_cols:
                pheno_table[grp_name] = np.nan
            else:
                mask = pheno_table[match_cols].eq(grp_name).any(axis=1)
                sub = scaled_df.loc[mask]
                if len(sub) > 0:
                    pheno_table.loc[sub.index, grp_name] = _run_group(sub, grp_name)

    pheno_table = pheno_table.replace(r".*-rest$", np.nan, regex=True)
    consolidated = pd.Series("Unknown", index=pheno_table.index, dtype=object)
    for col in pheno_table.columns:
        valid = pheno_table[col].notna()
        consolidated.loc[valid] = pheno_table.loc[valid, col]

    phenotyped = pd.DataFrame({
        id_col_out: df[id_col_out].values,
        image_col: df[image_col].values,
        "phenotype": consolidated.astype(str).values,
    })
    counts_df = (
        phenotyped["phenotype"]
        .value_counts()
        .rename_axis("phenotype")
        .reset_index(name="n_cells")
    )
    gates_out = gates_table.reset_index().rename(columns={"index": "marker"})
    scaled_out = scaled_df.round(5).copy()
    scaled_out.insert(0, id_col_out, df[id_col_out].values)

    params_used = {
        "cell_id_col": id_col_out,
        "cell_id_source": cell_id_source,
        "image_col": image_col,
        "gate": gate,
        "gmm_components": gmm_components,
        "clip_percentiles": [clip_lo, clip_hi],
        "strict_markers": strict_markers,
        "random_state": int(random_state),
        "n_cells": int(len(df)),
        "n_images": int(len(images)),
        "n_rule_markers_declared": int(len(declared_rule_markers)),
        "n_rule_markers_used": int(len(rule_markers)),
        "missing_rule_markers": missing_rule_markers,
        "zero_variance_gates": zero_variance_gates,
        "n_phenotypes_assigned": int(len(counts_df)),
        "sklearn_version": sklearn.__version__,
        "pandas_version": pd.__version__,
        "numpy_version": np.__version__,
        "estimator": f"per-image {gmm_components}-component GMM gating + [0,1] piecewise scaling + hierarchical rule phenotyping",
    }

    return {
        "phenotyped": phenotyped,
        "phenotype_counts": counts_df,
        "gates": gates_out,
        "scaled_markers": scaled_out,
        "params_used": params_used,
    }
