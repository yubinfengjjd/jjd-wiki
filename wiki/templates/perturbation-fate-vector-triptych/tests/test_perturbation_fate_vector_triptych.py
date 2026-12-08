"""Boundary stress-test & determinism suite for `perturbation-fate-vector-triptych`."""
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
CSV_NAME = "perturbation-vector-field-table.csv"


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
    with tempfile.TemporaryDirectory(prefix="test_vc_t2_") as tmp_s:
        tmp = Path(tmp_s)

        # 1. Default example + runtime <= 15s + equal-box & zero-midpoint assertions
        o1 = tmp / "out_default"
        r1, dt1 = _run(EXAMPLE_DIR, o1)
        assert r1.returncode == 0, f"Default render failed: {r1.stderr}"
        assert dt1 <= 15.0, f"Render exceeded 15s budget: {dt1:.2f}s"
        for fn in ("figure.png", "figure.pdf", "figure.svg", "params_used.json"):
            assert (o1 / fn).is_file() and (o1 / fn).stat().st_size > 0, f"Missing/empty {fn}"
        p1 = json.loads((o1 / "params_used.json").read_text(encoding="utf-8"))
        assert p1["score_midpoint"] == 0.0 and p1["n_cells"] == 420
        assert p1["n_dev_arrows"] > 10 and p1["n_ko_arrows"] > 10
        print(f"PASS  1_default_render ({dt1:.2f}s)")

        # 2. Boundary stress: 9 clusters + long cluster names + explicit WT + KO rows + fate_prob_delta + tiny vector magnitudes
        d2 = tmp / "d_stress"
        d2.mkdir()
        rng = np.random.default_rng(19)
        n_c = 180
        cts = [f"Differentiation_Sublineage_State_{i % 9}_LongName" for i in range(n_c)]
        x = rng.uniform(-50, 50, n_c)
        y = rng.uniform(-12, 12, n_c)
        df_wt = pd.DataFrame({
            "cell_id": [f"C{i:03d}" for i in range(n_c)],
            "perturbation": "WT",
            "cell_type": cts,
            "embed_1": x,
            "embed_2": y,
            "delta_1": rng.normal(0.002, 0.0005, n_c),
            "delta_2": rng.normal(0.001, 0.0005, n_c),
            "pseudotime": np.nan,
            "inner_product": np.nan,
            "fate_prob_delta": np.nan,
            "custom_batch": "B1",
        })
        df_ko = df_wt.copy()
        df_ko["perturbation"] = "SPI1_LONG_TF_KO"
        df_ko["delta_1"] = rng.normal(-0.002, 0.0006, n_c)
        df_ko["delta_2"] = rng.normal(-0.001, 0.0006, n_c)
        df_ko["fate_prob_delta"] = rng.uniform(-0.45, 0.45, n_c)
        pd.concat([df_wt, df_ko], ignore_index=True).to_csv(d2 / CSV_NAME, index=False)
        o2 = tmp / "out_stress"
        r2, _ = _run(d2, o2, {"score_col": "fate_prob_delta", "legend_position": "top", "embed_label": "FA2", "dpi": 150})
        assert r2.returncode == 0, f"Stress test failed: {r2.stderr}"
        p2 = json.loads((o2 / "params_used.json").read_text(encoding="utf-8"))
        assert p2["developmental_flow_mode"] == "explicit_wt_vectors"
        assert p2["active_score_column"] == "fate_prob_delta"
        assert p2["n_clusters"] == 9
        print("PASS  2_stress_9clusters_longlabels_wt_and_fateprob")

        # 3. Missing required column fails loudly; unknown/invalid style rejected
        d3 = _copy_ex(tmp / "d_miss")
        pd.read_csv(d3 / CSV_NAME).drop(columns=["delta_2"]).to_csv(d3 / CSV_NAME, index=False)
        r3, _ = _run(d3, tmp / "out_miss", {"dpi": 150})
        assert r3.returncode != 0 and "delta_2" in (r3.stderr + r3.stdout)

        r3u, _ = _run(EXAMPLE_DIR, tmp / "out_unk", {"bad_style_opt": True})
        assert r3u.returncode != 0
        r3b, _ = _run(EXAMPLE_DIR, tmp / "out_bad", {"grid_n": 1})
        assert r3b.returncode != 0
        print("PASS  3_negative_guards_missing_col_and_bad_style")

        # 4. Row/column permutation invariance + cross-process determinism
        d4 = _copy_ex(tmp / "d_perm")
        df4 = pd.read_csv(d4 / CSV_NAME).sample(frac=1.0, random_state=99).reset_index(drop=True)
        df4 = df4[list(reversed(df4.columns.tolist()))]
        df4.to_csv(d4 / CSV_NAME, index=False)
        o4a, o4b = tmp / "out_det_a", tmp / "out_det_b"
        ra, _ = _run(EXAMPLE_DIR, o4a, {"dpi": 150})
        rb, _ = _run(d4, o4b, {"dpi": 150})
        assert ra.returncode == 0 and rb.returncode == 0
        assert (o4a / "params_used.json").read_text(encoding="utf-8") == (o4b / "params_used.json").read_text(encoding="utf-8")
        ima = np.asarray(Image.open(o4a / "figure.png").convert("RGB"), dtype=int)
        imb = np.asarray(Image.open(o4b / "figure.png").convert("RGB"), dtype=int)
        assert float(np.mean(np.abs(ima - imb))) == 0.0
        print("PASS  4_permutation_invariance_and_determinism")

        # 5. Zero drive-letter leaks + zero inline stat tests
        pat = re.compile(r"(?<![A-Za-z0-9_])[A-Za-z]:[/\\]")
        for fp in (TPL_DIR / "spec.json", TPL_DIR / "runtime.json", RENDER_R, EXAMPLE_DIR / CSV_NAME, o1 / "params_used.json", o1 / "figure.svg"):
            hits = pat.findall(fp.read_text(encoding="utf-8", errors="ignore"))
            assert not hits, f"Drive-letter path leak {hits} in {fp.name}"
        src = RENDER_R.read_text(encoding="utf-8")
        for fn_ban in ("wilcox.test", "t.test", "cor.test", "chisq.test", "fisher.test", "kruskal.test", "p.adjust("):
            assert fn_ban not in src, f"Forbidden inline stat test '{fn_ban}' found in render.R"
        print("PASS  5_zero_path_leaks_and_no_inline_tests")

        # 6. Non-isotropic aspect (< 0.35) arrow bounds + partial-NA pseudotime alignment regression
        d6 = tmp / "d_non_iso"
        d6.mkdir()
        rng6 = np.random.default_rng(108)
        n6 = 70
        x6 = np.linspace(0.05, 5.10, n6) + rng6.normal(0, 0.08, n6)
        y6 = np.linspace(0.0, 1.15, n6) * 0.4 + rng6.normal(0.3, 0.22, n6)
        pt6 = np.linspace(0.0, 1.0, n6)
        pt6[[3, 17, 42]] = np.nan  # partial NA pseudotime must not recycle vectors
        pd.DataFrame({
            "cell_id": [f"CELL{i:02d}" for i in range(n6)],
            "perturbation": ["TF_FLAT_KO"] * n6,
            "cell_type": ["Prog" if i < 35 else "Diff" for i in range(n6)],
            "embed_1": x6,
            "embed_2": y6,
            "delta_1": rng6.uniform(-1.1, 1.0, n6),
            "delta_2": rng6.uniform(-0.85, 0.85, n6),
            "pseudotime": pt6,
            "inner_product": np.nan,
            "fate_prob_delta": np.nan,
        }).to_csv(d6 / CSV_NAME, index=False)
        o6 = tmp / "out_non_iso"
        r6, _ = _run(d6, o6, {"dpi": 150})
        assert r6.returncode == 0, f"Non-isotropic render failed: {r6.stderr}"
        p6 = json.loads((o6 / "params_used.json").read_text(encoding="utf-8"))
        assert p6["use_fixed_aspect"] is False and p6["aspect_ratio"] < 0.35
        assert p6["arrows_within_bounds"] is True, "Non-isotropic arrows escaped (x_lim, y_lim)!"
        assert p6["n_dev_arrows"] > 0 and p6["n_ko_arrows"] > 0
        assert p6["active_score_column"] == "computed_dev_alignment"
        print("PASS  6_non_isotropic_aspect_arrows_within_bounds_and_partial_na_pt")

    print("ALL_TESTS_PASSED (6/6)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
