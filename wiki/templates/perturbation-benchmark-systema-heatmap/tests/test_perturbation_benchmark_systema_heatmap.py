"""Boundary stress-test & determinism suite for `perturbation-benchmark-systema-heatmap`."""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

import numpy as np
import pandas as pd
from PIL import Image

TPL_DIR = Path(__file__).resolve().parents[1]
RENDER_R = TPL_DIR / "code" / "render.R"
EXAMPLE_DIR = TPL_DIR / "example"
CSV_NAME = "perturbation-benchmark-score-table.csv"


def _r_env() -> dict[str, str]:
    env = os.environ.copy()
    env.setdefault("OPENBLAS_NUM_THREADS", "1")
    env.setdefault("OMP_NUM_THREADS", "1")
    env.setdefault("MKL_NUM_THREADS", "1")
    r_libs = env.get("RWIKI_R_LIBS") or env.get("R_LIBS_USER") or ""
    if r_libs:
        env["R_LIBS_USER"] = r_libs
    return env


def _rscript() -> str:
    cand = os.environ.get("RWIKI_RSCRIPT") or shutil.which("Rscript") or "Rscript"
    return cand


def _run(data_dir: Path, out_dir: Path, style: dict | None = None) -> tuple[subprocess.CompletedProcess, float]:
    cmd = [_rscript(), "--vanilla", str(RENDER_R), "--data", str(data_dir), "--out", str(out_dir)]
    if style is not None:
        sf = out_dir.parent / f"style_{out_dir.name}.json"
        sf.write_text(json.dumps(style), encoding="utf-8")
        cmd += ["--style", str(sf)]
    t0 = time.perf_counter()
    res = subprocess.run(cmd, capture_output=True, text=True, env=_r_env())
    return res, time.perf_counter() - t0


def _copy_ex(dst: Path) -> Path:
    shutil.copytree(EXAMPLE_DIR, dst)
    return dst


def main() -> int:
    with tempfile.TemporaryDirectory(prefix="test_vc_t4_") as tmp_s:
        tmp = Path(tmp_s)

        # 1. Default example + cold-start budget <= 25s (Windows ComplexHeatmap first load) + baseline threshold verification
        o1 = tmp / "out_default"
        r1, dt1 = _run(EXAMPLE_DIR, o1)
        assert r1.returncode == 0, f"Default render failed: {r1.stderr}"
        assert dt1 <= 25.0, f"Cold-start render exceeded 25s budget: {dt1:.2f}s"
        for fn in ("figure.png", "figure.pdf", "figure.svg", "params_used.json"):
            assert (o1 / fn).is_file() and (o1 / fn).stat().st_size > 0
        p1 = json.loads((o1 / "params_used.json").read_text(encoding="utf-8"))
        assert p1["n_models"] == 7 and p1["n_metrics"] == 9
        assert p1["strongest_simple_baseline"] == "Linear_Additive"
        assert "scGPT_ZeroShot" not in p1["models_beating_simple_baseline"]
        assert "GEARS_GNN" in p1["models_beating_simple_baseline"]
        print(f"PASS  1_default_render ({dt1:.2f}s)")

        # 2. Boundary stress: 11 models + 12 metrics + long labels + no ALL_MACRO_MEAN (auto-aggregates perturbations) + extreme values
        d2 = tmp / "d_stress"
        d2.mkdir()
        rng = np.random.default_rng(31)
        mods = [
            ("Long_Foundation_Transformer_Model_V3", "foundation_model"),
            ("Deep_Causal_GRN_Architecture_Alpha", "grn_mechanistic"),
            ("Equivariant_Graph_Neural_Net_Beta", "gnn_perturbation"),
            ("Conditional_Flow_Matching_Perturb", "generative_flow"),
            ("Hybrid_Multimodal_VirtualCell_XL", "custom_hybrid"),
            ("Sparse_Ridge_Linear_Baseline", "baseline_linear"),
            ("Global_Perturbation_Mean_Baseline", "baseline_null"),
            ("Unperturbed_Control_Mean_Null", "baseline_null"),
            ("ZeroShot_Embedding_Adapter_V2", "foundation_model"),
            ("Mechanistic_ODE_Splicing_Net", "grn_mechanistic"),
            ("Ablated_NoGO_Graph_Predictor", "gnn_perturbation"),
        ]
        mets = [
            (f"metric_sys_{i}", "systema_pert_mean", "true") for i in range(4)
        ] + [
            (f"metric_ctrl_{i}", "ctrl_mean", "true") for i in range(4)
        ] + [
            (f"metric_dist_extremely_long_name_{i}", "distribution", "false") for i in range(4)
        ]
        rows = []
        for pert in ("MYC+ctrl", "TP53+MYC"):
            for mod, cat in mods:
                for mn, rf, hib in mets:
                    val = float(rng.uniform(-0.8, 0.99)) if hib == "true" else float(rng.uniform(0.01, 45.0))
                    rows.append({
                        "model_name": mod, "model_category": cat, "dataset_id": "stress_ds",
                        "split_regime": "unseen_combo", "perturbation": pert,
                        "metric_name": mn, "reference_frame": rf, "metric_value": val,
                        "higher_is_better": hib, "n_genes_eval": 500, "extra_meta": "keep",
                    })
        pd.DataFrame(rows).to_csv(d2 / CSV_NAME, index=False)
        o2 = tmp / "out_stress"
        r2, _ = _run(d2, o2, {"cell_w_mm": 11.5, "cell_h_mm": 8.0, "dpi": 150, "title": "Stress Benchmark"})
        assert r2.returncode == 0, f"Stress render failed: {r2.stderr}"
        p2 = json.loads((o2 / "params_used.json").read_text(encoding="utf-8"))
        assert p2["aggregation_mode"] == "macro_mean_across_perturbations"
        assert p2["n_models"] == 11 and p2["n_metrics"] == 12
        print("PASS  2_stress_11models_12metrics_longlabels_auto_agg")

        # 3. Missing required column & bad style rejected
        d3 = _copy_ex(tmp / "d_miss")
        pd.read_csv(d3 / CSV_NAME).drop(columns=["higher_is_better"]).to_csv(d3 / CSV_NAME, index=False)
        r3, _ = _run(d3, tmp / "out_miss", {"dpi": 150})
        assert r3.returncode != 0 and "higher_is_better" in (r3.stderr + r3.stdout)

        r3u, _ = _run(EXAMPLE_DIR, tmp / "out_unk", {"bogus_param": "x"})
        assert r3u.returncode != 0
        r3b, _ = _run(EXAMPLE_DIR, tmp / "out_bad", {"cell_w_mm": 1.0})
        assert r3b.returncode != 0
        print("PASS  3_negative_guards_missing_col_and_bad_style")

        # 4. Permutation invariance + cross-process determinism
        d4 = _copy_ex(tmp / "d_perm")
        df4 = pd.read_csv(d4 / CSV_NAME).sample(frac=1.0, random_state=55).reset_index(drop=True)
        df4 = df4[list(reversed(df4.columns.tolist()))]
        df4.to_csv(d4 / CSV_NAME, index=False)
        o4a, o4b = tmp / "out_det_a", tmp / "out_det_b"
        ra, dt_warm = _run(EXAMPLE_DIR, o4a, {"dpi": 150})
        rb, _ = _run(d4, o4b, {"dpi": 150})
        assert ra.returncode == 0 and rb.returncode == 0
        assert dt_warm <= 15.0, f"Warm render exceeded 15s budget: {dt_warm:.2f}s"
        assert (o4a / "params_used.json").read_text(encoding="utf-8") == (o4b / "params_used.json").read_text(encoding="utf-8")
        ima = np.asarray(Image.open(o4a / "figure.png").convert("RGB"), dtype=int)
        imb = np.asarray(Image.open(o4b / "figure.png").convert("RGB"), dtype=int)
        assert float(np.mean(np.abs(ima - imb))) == 0.0
        print("PASS  4_permutation_invariance_and_determinism")

        # 5. Zero drive-letter leaks + zero inline hypothesis tests
        pat = re.compile(r"(?<![A-Za-z0-9_])[A-Za-z]:[/\\]")
        for fp in (TPL_DIR / "spec.json", TPL_DIR / "runtime.json", RENDER_R, EXAMPLE_DIR / CSV_NAME, o1 / "params_used.json", o1 / "figure.svg"):
            hits = pat.findall(fp.read_text(encoding="utf-8", errors="ignore"))
            assert not hits, f"Drive-letter path leak {hits} in {fp.name}"
        src = RENDER_R.read_text(encoding="utf-8")
        for fn_ban in ("wilcox.test", "t.test", "cor.test", "chisq.test", "fisher.test", "kruskal.test", "p.adjust("):
            assert fn_ban not in src, f"Forbidden inline stat test '{fn_ban}' found in render.R"
        print("PASS  5_zero_path_leaks_and_no_inline_tests")

    print("ALL_TESTS_PASSED (5/5)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
