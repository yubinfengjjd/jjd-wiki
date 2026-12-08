"""Boundary stress-test & determinism suite for `virtual-ko-gene-rank-lollipop`."""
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
CSV_NAME = "virtual-ko-gene-rank-table.csv"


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
    with tempfile.TemporaryDirectory(prefix="test_vc_t1_") as tmp_s:
        tmp = Path(tmp_s)

        # 1. Default example + runtime <= 15s + full artifact check
        o1 = tmp / "out_default"
        r1, dt1 = _run(EXAMPLE_DIR, o1)
        assert r1.returncode == 0, f"Default render failed: {r1.stderr}"
        assert dt1 <= 15.0, f"Render exceeded 15s budget: {dt1:.2f}s"
        for fn in ("figure.png", "figure.pdf", "figure.svg", "params_used.json"):
            assert (o1 / fn).is_file() and (o1 / fn).stat().st_size > 0, f"Missing/empty {fn}"
        p1 = json.loads((o1 / "params_used.json").read_text(encoding="utf-8"))
        assert p1["n_genes_total"] == 45 and p1["n_significant"] == 16
        print(f"PASS  1_default_render ({dt1:.2f}s)")

        # 2. Boundary stress: 100 genes + ultra-long gene labels + extreme negative/positive Z + distance metric
        d2 = tmp / "d_stress"
        d2.mkdir()
        rng = np.random.default_rng(7)
        n2 = 100
        zs = np.linspace(12.5, -4.8, n2)
        dists = np.linspace(4.2, 0.0002, n2)
        pvals = np.concatenate([[1e-50], np.geomspace(1e-8, 0.99, n2 - 1)])
        padj = np.minimum(1.0, pvals * n2 / np.arange(1, n2 + 1))
        genes = ["SUPER_LONG_TARGET_GENE_ISOFORM_ALPHA_01"] + [
            f"LONG_DOWNSTREAM_RESPONSE_LOCUS_{i:03d}_VARIANT" for i in range(2, n2 + 1)
        ]
        pd.DataFrame({
            "perturbation_gene": genes[0],
            "gene": genes,
            "distance": dists,
            "z_score": zs,
            "p_value": pvals,
            "p_adj": padj,
            "rank": np.arange(1, n2 + 1),
            "extra_user_col": rng.integers(0, 5, n2),
        }).to_csv(d2 / CSV_NAME, index=False)
        o2 = tmp / "out_stress"
        r2, _ = _run(d2, o2, {"rank_metric": "distance", "frame_style": "classic", "top_k_bar": 22, "legend_position": "bottom", "dpi": 150})
        assert r2.returncode == 0, f"Boundary stress failed: {r2.stderr}"
        p2 = json.loads((o2 / "params_used.json").read_text(encoding="utf-8"))
        assert p2["n_genes_total"] == 100 and p2["style_effective"]["rank_metric"] == "distance"
        print("PASS  2_stress_100genes_longlabels_distance")

        # 3. Minimal 6-gene single-significant (like minimal Wave 1 GenKI/scTenifoldKnk smoke output)
        d3 = tmp / "d_small"
        d3.mkdir()
        pd.DataFrame({
            "perturbation_gene": ["GENE00"] * 6,
            "gene": ["GENE00", "GENE01", "GENE02", "GENE03", "GENE04", "GENE05"],
            "distance": [3.2, 0.11, 0.08, 0.05, 0.02, 0.004],
            "z_score": [4.89, -0.06, -0.10, -0.15, -0.20, -0.24],
            "p_value": [6e-7, 0.86, 0.89, 0.92, 0.95, 0.99],
            "p_adj": [1.5e-5, 0.99, 0.99, 0.99, 0.99, 0.99],
            "rank": [1, 2, 3, 4, 5, 6],
        }).to_csv(d3 / CSV_NAME, index=False)
        r3, _ = _run(d3, tmp / "out_small", {"dpi": 150})
        assert r3.returncode == 0, f"Minimal 6-gene failed: {r3.stderr}"
        print("PASS  3_minimal_6gene_single_sig")

        # 4. Missing required column fails loudly; unknown/invalid style fails fast
        d4 = _copy_ex(tmp / "d_miss")
        pd.read_csv(d4 / CSV_NAME).drop(columns=["z_score"]).to_csv(d4 / CSV_NAME, index=False)
        r4, _ = _run(d4, tmp / "out_miss", {"dpi": 150})
        assert r4.returncode != 0 and "z_score" in (r4.stderr + r4.stdout)

        r4u, _ = _run(EXAMPLE_DIR, tmp / "out_unk", {"bogus_key": 1})
        assert r4u.returncode != 0 and "bogus_key" in (r4u.stderr + r4u.stdout)

        r4b, _ = _run(EXAMPLE_DIR, tmp / "out_bad", {"fdr_threshold": 1.5})
        assert r4b.returncode != 0
        print("PASS  4_negative_guards_missing_col_and_bad_style")

        # 5. Row/column permutation invariance + cross-process determinism
        d5 = _copy_ex(tmp / "d_perm")
        df5 = pd.read_csv(d5 / CSV_NAME).iloc[::-1].reset_index(drop=True)
        df5 = df5[list(reversed(df5.columns.tolist()))]
        df5.to_csv(d5 / CSV_NAME, index=False)
        o5a, o5b = tmp / "out_det_a", tmp / "out_det_b"
        ra, _ = _run(EXAMPLE_DIR, o5a, {"dpi": 150})
        rb, _ = _run(d5, o5b, {"dpi": 150})
        assert ra.returncode == 0 and rb.returncode == 0
        assert (o5a / "params_used.json").read_text(encoding="utf-8") == (o5b / "params_used.json").read_text(encoding="utf-8")
        ima = np.asarray(Image.open(o5a / "figure.png").convert("RGB"), dtype=int)
        imb = np.asarray(Image.open(o5b / "figure.png").convert("RGB"), dtype=int)
        assert float(np.mean(np.abs(ima - imb))) == 0.0, "Permutation/determinism pixel diff != 0"
        print("PASS  5_permutation_invariance_and_determinism")

        # 6. Zero drive-letter path leaks + zero inline hypothesis test calls
        pat = re.compile(r"(?<![A-Za-z0-9_])[A-Za-z]:[/\\]")
        for fp in (TPL_DIR / "spec.json", TPL_DIR / "runtime.json", RENDER_R, EXAMPLE_DIR / CSV_NAME, o1 / "params_used.json", o1 / "figure.svg"):
            hits = pat.findall(fp.read_text(encoding="utf-8", errors="ignore"))
            assert not hits, f"Drive-letter path leak {hits} in {fp.name}"
        src = RENDER_R.read_text(encoding="utf-8")
        for fn_ban in ("wilcox.test", "t.test", "cor.test", "chisq.test", "fisher.test", "kruskal.test", "p.adjust("):
            assert fn_ban not in src, f"Forbidden inline stat test '{fn_ban}' found in render.R"
        print("PASS  6_zero_path_leaks_and_no_inline_tests")

    print("ALL_TESTS_PASSED (6/6)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
