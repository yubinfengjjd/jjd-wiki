"""Boundary stress-test & determinism suite for `perturbation-response-gi-panel`."""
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
CSV_NAME = "perturbation-response-profile-table.csv"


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
    with tempfile.TemporaryDirectory(prefix="test_vc_t3_") as tmp_s:
        tmp = Path(tmp_s)

        # 1. Default example + runtime <= 15s + GI regime verification
        o1 = tmp / "out_default"
        r1, dt1 = _run(EXAMPLE_DIR, o1)
        assert r1.returncode == 0, f"Default render failed: {r1.stderr}"
        assert dt1 <= 15.0, f"Render exceeded 15s budget: {dt1:.2f}s"
        for fn in ("figure.png", "figure.pdf", "figure.svg", "params_used.json"):
            assert (o1 / fn).is_file() and (o1 / fn).stat().st_size > 0
        p1 = json.loads((o1 / "params_used.json").read_text(encoding="utf-8"))
        assert p1["panel_a_mode"] == "pred_vs_obs_scatter"
        assert p1["panel_b_mode"] == "gi_quadrant"
        assert p1["additive_baseline_source"] == "sum_of_constituent_single_ko"
        assert p1["descriptive_metrics"]["pearson_r"] > 0.8
        print(f"PASS  1_default_render ({dt1:.2f}s)")

        # 2. Boundary stress: unseen extrapolation (delta_obs all NA) + pure single_ko (gi all NA) + long gene labels + extreme scale
        d2 = tmp / "d_unseen"
        d2.mkdir()
        n2 = 18
        dpred = np.linspace(-8.5, 9.2, n2)
        pd.DataFrame({
            "perturbation": ["UNSEEN_TF_LONG_PERT+ctrl"] * n2,
            "perturbation_type": ["single_ko"] * n2,
            "gene": [f"EXTREME_TARGET_RESPONSE_GENE_{i:02d}_LONG" for i in range(n2)],
            "pred_mean": 10.0 + dpred,
            "ctrl_mean": [10.0] * n2,
            "delta_pred": dpred,
            "extra_annotation": ["ok"] * n2,
        }).to_csv(d2 / CSV_NAME, index=False)
        o2 = tmp / "out_unseen"
        r2, _ = _run(d2, o2, {"frame_style": "classic", "legend_position": "bottom", "dpi": 150})
        assert r2.returncode == 0, f"Unseen fallback failed: {r2.stderr}"
        p2 = json.loads((o2 / "params_used.json").read_text(encoding="utf-8"))
        assert p2["panel_a_mode"] == "unseen_pred_waterfall"
        assert p2["panel_b_mode"] == "top_deg_paired_dumbbell"
        print("PASS  2_stress_unseen_single_ko_and_long_labels")

        # 3. Double-KO only (no single_ko rows) -> algebraic delta_minus_gi path + custom focus_perturbation
        d3 = tmp / "d_dbl_only"
        d3.mkdir()
        df_ex = pd.read_csv(EXAMPLE_DIR / CSV_NAME)
        df_ex[df_ex["perturbation_type"] == "double_ko"].to_csv(d3 / CSV_NAME, index=False)
        o3 = tmp / "out_dbl"
        r3, _ = _run(d3, o3, {"focus_perturbation": "CEBPA+KLF1", "gi_threshold": 0.30, "show_errorbars": False, "dpi": 150})
        assert r3.returncode == 0, f"Double-only render failed: {r3.stderr}"
        p3 = json.loads((o3 / "params_used.json").read_text(encoding="utf-8"))
        assert p3["additive_baseline_source"] == "algebraic_delta_minus_gi"
        print("PASS  3_double_only_algebraic_gi_and_style_override")

        # 4. Missing required column & invalid/unknown style fail fast
        d4 = _copy_ex(tmp / "d_miss")
        pd.read_csv(d4 / CSV_NAME).drop(columns=["delta_pred"]).to_csv(d4 / CSV_NAME, index=False)
        r4, _ = _run(d4, tmp / "out_miss", {"dpi": 150})
        assert r4.returncode != 0 and "delta_pred" in (r4.stderr + r4.stdout)

        r4u, _ = _run(EXAMPLE_DIR, tmp / "out_unk", {"unknown_opt": 42})
        assert r4u.returncode != 0
        r4b, _ = _run(EXAMPLE_DIR, tmp / "out_bad", {"gi_threshold": -0.1})
        assert r4b.returncode != 0
        print("PASS  4_negative_guards_missing_col_and_bad_style")

        # 5. Permutation invariance + cross-process determinism
        d5 = _copy_ex(tmp / "d_perm")
        df5 = pd.read_csv(d5 / CSV_NAME).sample(frac=1.0, random_state=77).reset_index(drop=True)
        df5 = df5[list(reversed(df5.columns.tolist()))]
        df5.to_csv(d5 / CSV_NAME, index=False)
        o5a, o5b = tmp / "out_det_a", tmp / "out_det_b"
        ra, _ = _run(EXAMPLE_DIR, o5a, {"dpi": 150})
        rb, _ = _run(d5, o5b, {"dpi": 150})
        assert ra.returncode == 0 and rb.returncode == 0
        assert (o5a / "params_used.json").read_text(encoding="utf-8") == (o5b / "params_used.json").read_text(encoding="utf-8")
        ima = np.asarray(Image.open(o5a / "figure.png").convert("RGB"), dtype=int)
        imb = np.asarray(Image.open(o5b / "figure.png").convert("RGB"), dtype=int)
        assert float(np.mean(np.abs(ima - imb))) == 0.0
        print("PASS  5_permutation_invariance_and_determinism")

        # 6. Zero drive-letter leaks + zero inline hypothesis tests
        pat = re.compile(r"(?<![A-Za-z0-9_])[A-Za-z]:[/\\]")
        for fp in (TPL_DIR / "spec.json", TPL_DIR / "runtime.json", RENDER_R, EXAMPLE_DIR / CSV_NAME, o1 / "params_used.json", o1 / "figure.svg"):
            hits = pat.findall(fp.read_text(encoding="utf-8", errors="ignore"))
            assert not hits, f"Drive-letter path leak {hits} in {fp.name}"
        src = RENDER_R.read_text(encoding="utf-8")
        for fn_ban in ("wilcox.test", "t.test", "cor.test", "chisq.test", "fisher.test", "kruskal.test", "p.adjust("):
            assert fn_ban not in src, f"Forbidden inline stat test '{fn_ban}' found in render.R"
        print("PASS  6_zero_path_leaks_and_no_inline_tests")

        # 7. Zero-sample category legend completeness (all legend dot glyphs present even with 0 rows in subset)
        d7 = tmp / "d_zero_cat"
        d7.mkdir()
        n7 = 16
        # Panel A: strictly positive obs & pred (0 Down-concordant, 0 Discordant)
        # Panel B: only Additive and Synergy (0 Buffering, 0 Epistasis)
        d_obs7 = np.linspace(0.25, 1.60, n7)
        d_pred7 = np.linspace(0.22, 1.55, n7)
        gi7 = np.array([0.02] * 10 + [0.35, 0.42, 0.48, 0.52, 0.58, 0.62])
        pd.DataFrame({
            "perturbation": ["G00+G01"] * n7,
            "perturbation_type": ["double_ko"] * n7,
            "gene": [f"G{i:02d}" for i in range(n7)],
            "pred_mean": 1.2 + d_pred7,
            "ctrl_mean": [1.2] * n7,
            "delta_pred": d_pred7,
            "obs_mean": 1.2 + d_obs7,
            "delta_obs": d_obs7,
            "gi_synergy_score": gi7,
            "cell_type": ["K562"] * n7,
        }).to_csv(d7 / CSV_NAME, index=False)
        o7 = tmp / "out_zero_cat"
        r7, _ = _run(d7, o7, {"dpi": 150})
        assert r7.returncode == 0, f"Zero-category legend render failed: {r7.stderr}"
        p7 = json.loads((o7 / "params_used.json").read_text(encoding="utf-8"))
        assert p7["gi_regime_counts"].get("Buffering", 0) == 0
        assert p7["gi_regime_counts"].get("Epistasis", 0) == 0
        svg7 = (o7 / "figure.svg").read_text(encoding="utf-8").lower()
        # Every zero-count legend category hex fill MUST still be rendered on SVG circle glyphs!
        for hex_col in ("#b2182b", "#2166ac", "#7f8c8d", "#7b3294", "#b8c2cc"):
            assert hex_col in svg7, f"Missing zero-count legend dot color {hex_col} in figure.svg!"
        print("PASS  7_zero_sample_category_legend_dots_intact")

    print("ALL_TESTS_PASSED (7/7)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
