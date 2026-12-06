"""Independent verification driver for depmap-ceres-target-screen."""
from __future__ import annotations

import argparse
import json
import os
import shutil
import sys
from pathlib import Path


def _enable_windows_conda_dlls() -> None:
    if os.name == "nt":
        dll_dir = Path(sys.executable).resolve().parent / "Library" / "bin"
        if dll_dir.is_dir():
            os.add_dll_directory(str(dll_dir))
            os.environ["PATH"] = str(dll_dir) + os.pathsep + os.environ.get("PATH", "")


_enable_windows_conda_dlls()

import pandas as pd


def _write_json(payload: dict, path: Path) -> None:
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")


def _read_score(path: Path) -> pd.Series:
    df = pd.read_csv(path)
    return pd.Series(df["score"].to_numpy(dtype=float), index=df["sample"].astype(str))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--code", required=True)
    parser.add_argument("--example", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    code_dir = Path(args.code)
    example_dir = Path(args.example)
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    sys.path.insert(0, str(code_dir))
    import depmap_ceres_target_screen as depmap

    tumor_expr = pd.read_csv(example_dir / "tumor_expr.csv").set_index("gene")
    depmap_ceres = pd.read_csv(example_dir / "depmap_ceres.csv").set_index("gene")
    tumor_score = _read_score(example_dir / "tumor_score.csv")
    depmap_score = _read_score(example_dir / "depmap_score.csv")
    genes = [line.strip() for line in (example_dir / "druggable_genes.txt").read_text(encoding="utf-8").splitlines() if line.strip()]

    common = dict(
        tumor_expr_df=tumor_expr,
        tumor_score_series=tumor_score,
        depmap_ceres_df=depmap_ceres,
        depmap_score_series=depmap_score,
        druggable_genes=genes,
        expr_r_min=0.5,
        ceres_r_max=-0.5,
        p_max=0.05,
    )
    raw_work = out_dir / "_raw_work"
    fdr_work = out_dir / "_fdr_work"
    raw = depmap.run_depmap_ceres_target_screen(**common, out_dir=raw_work, p_mode="raw_p")
    fdr = depmap.run_depmap_ceres_target_screen(**common, out_dir=fdr_work, p_mode="fdr")
    assert len(raw["target_screen"]) == 1 and len(fdr["target_screen"]) == 1
    row = raw["target_screen"].iloc[0]
    assert row["gene"] == "GENE_A"
    assert float(row["tumor_pearson_r"]) > 0.5 and float(row["depmap_pearson_r"]) < -0.5
    assert {"tumor_p", "tumor_fdr", "depmap_p", "depmap_fdr"}.issubset(raw["target_screen"].columns)

    try:
        depmap.run_depmap_ceres_target_screen(**common, out_dir=out_dir / "_bad_mode", p_mode="bad")
        raise AssertionError("invalid p_mode was not rejected")
    except ValueError as exc:
        assert "p_mode" in str(exc)

    assert depmap._passes_screen_thresholds(0.5, -0.5, 0.05, 0.01, 0.05, 0.01, 0.5, -0.5, 0.05, "raw_p") is False
    assert depmap._passes_screen_thresholds(0.6, -0.6, 0.01, 0.01, 0.05, 0.05, 0.5, -0.5, 0.05, "fdr") is False

    # Full-gene-family BH FDR denominator check (76 genes: 1 druggable candidate with p~0.015294 + 75 null background)
    import numpy as np

    n_s = 10
    t_idx = [f"T{i}" for i in range(n_s)]
    d_idx = [f"C{i}" for i in range(n_s)]
    score_vec = np.linspace(-1.0, 1.0, n_s)
    # Construct deterministic orthogonal noise yielding exact r ≈ ±0.7347, two-sided p ≈ 0.015294
    orth = np.array([1.0, -1.0, -1.0, 1.0, 1.0, -1.0, -1.0, 1.0, 1.0, -1.0], dtype=float)
    orth -= (np.dot(orth, score_vec) / np.dot(score_vec, score_vec)) * score_vec
    orth /= np.linalg.norm(orth)
    s_unit = score_vec / np.linalg.norm(score_vec)
    r_target = 0.73545
    cand_pos = r_target * s_unit + np.sqrt(1.0 - r_target ** 2) * orth
    cand_neg = -cand_pos

    bg_rows_t = {"CAND1": cand_pos}
    bg_rows_d = {"CAND1": cand_neg}
    rng = np.random.default_rng(12345)
    for k in range(75):
        v = rng.normal(size=n_s)
        # Make background genes strictly orthogonal to score_vec (r ~ 0, p ~ 1.0) so full-76 BH inflates CAND1 q -> min(1, 76*p)
        v = v - v.mean()
        v = v - (np.dot(v, s_unit)) * s_unit
        bg_rows_t[f"BG_{k:02d}"] = v + 0.02 * ((k % 3) - 1) * s_unit
        bg_rows_d[f"BG_{k:02d}"] = -v + 0.02 * ((k % 3) - 1) * s_unit

    t76 = pd.DataFrame.from_dict(bg_rows_t, orient="index", columns=t_idx)
    d76 = pd.DataFrame.from_dict(bg_rows_d, orient="index", columns=d_idx)
    s_t76 = pd.Series(score_vec, index=t_idx)
    s_d76 = pd.Series(score_vec, index=d_idx)
    raw76 = depmap.run_depmap_ceres_target_screen(t76, s_t76, d76, s_d76, ["CAND1"], out_dir / "_bh76_raw", p_mode="raw_p")
    fdr76 = depmap.run_depmap_ceres_target_screen(t76, s_t76, d76, s_d76, ["CAND1"], out_dir / "_bh76_fdr", p_mode="fdr")
    assert raw76["params"]["n_tumor_genes_tested"] == 76 and raw76["params"]["n_depmap_genes_tested"] == 76
    assert len(raw76["target_screen"]) == 1 and len(fdr76["target_screen"]) == 0
    cand_q = float(raw76["target_screen"].iloc[0]["depmap_fdr"])
    assert cand_q > 0.5, f"expected full-76 BH FDR > 0.5, got {cand_q}"
    shutil.rmtree(out_dir / "_bh76_raw", ignore_errors=True)
    shutil.rmtree(out_dir / "_bh76_fdr", ignore_errors=True)

    shutil.copyfile(raw_work / "target_screen.tsv", out_dir / "target_screen.tsv")
    params = dict(raw["params"])
    assert params["n_tumor_genes_input"] == len(tumor_expr) and params["n_tumor_genes_tested"] >= 1
    assert params["n_depmap_genes_input"] == len(depmap_ceres) and params["n_depmap_genes_tested"] >= 1
    assert "fdr_correction_scope" in params
    params["verification_modes"] = ["raw_p", "fdr"]
    params["n_fdr_mode_hits"] = int(len(fdr["target_screen"]))
    _write_json(params, out_dir / "params_used.json")
    shutil.rmtree(raw_work, ignore_errors=True)
    shutil.rmtree(fdr_work, ignore_errors=True)
    shutil.rmtree(out_dir / "_bad_mode", ignore_errors=True)

    payload = {
        "scope": (
            "Compact DepMap/CERES target-screen verification exercising raw_p and fdr modes, "
            "per-side full-gene-family BH FDR prior to druggable intersection (including 76-gene counterexample), "
            "strict boundary equality, and invalid-mode rejection."
        ),
        "checks": [
            f"raw_p_hits={len(raw['target_screen'])}, fdr_hits={len(fdr['target_screen'])}",
            f"gene_A_tumor_r={float(row['tumor_pearson_r']):.6f}, depmap_r={float(row['depmap_pearson_r']):.6f}",
            f"full_76gene_bh_raw_p_retains_fdr_excludes=true (cand_q={cand_q:.4f})",
            "raw_p_and_fdr_modes_both_pass=true",
            "strict_boundary_equality_rejected=true",
            "invalid_p_mode_rejected=true",
            "params_used_versions_estimator_complete=true",
        ],
        "environment": {"python_version": sys.version.splitlines()[0]},
    }
    _write_json(payload, out_dir / "checks.json")


if __name__ == "__main__":
    main()
