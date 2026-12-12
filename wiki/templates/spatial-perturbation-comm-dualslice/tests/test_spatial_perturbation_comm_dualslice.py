"""Boundary stress-test & determinism suite for `spatial-perturbation-comm-dualslice`."""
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
CSV_NAME = "spatial-perturbation-comm-table.csv"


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
    return os.environ.get("RWIKI_RSCRIPT") or shutil.which("Rscript") or "Rscript"


def _run(
    data_dir: Path,
    out_dir: Path,
    style: dict | None = None,
    extra_args: list[str] | None = None,
) -> tuple[subprocess.CompletedProcess, float]:
    cmd = [_rscript(), "--vanilla", str(RENDER_R), "--data", str(data_dir), "--out", str(out_dir)]
    if style is not None:
        sf = out_dir.parent / f"style_{out_dir.name}.json"
        sf.write_text(json.dumps(style), encoding="utf-8")
        cmd += ["--style", str(sf)]
    if extra_args:
        cmd += list(extra_args)
    t0 = time.perf_counter()
    res = subprocess.run(cmd, capture_output=True, text=True, env=_r_env())
    return res, time.perf_counter() - t0


def _copy_ex(dst: Path) -> Path:
    shutil.copytree(EXAMPLE_DIR, dst)
    return dst


def test_1_default_example_render() -> None:
    with tempfile.TemporaryDirectory(prefix="test_vc_t5_1_") as tmp_s:
        o1 = Path(tmp_s) / "out_default"
        r1, dt1 = _run(EXAMPLE_DIR, o1)
        assert r1.returncode == 0, f"Default render failed: {r1.stderr}"
        assert dt1 <= 15.0, f"Render exceeded 15s budget: {dt1:.2f}s"
        for fn in ("figure.png", "figure.pdf", "figure.svg", "params_used.json"):
            assert (o1 / fn).is_file() and (o1 / fn).stat().st_size > 0, f"Missing/empty {fn}"
        p1 = json.loads((o1 / "params_used.json").read_text(encoding="utf-8"))
        assert p1["template_id"] == "spatial-perturbation-comm-dualslice"
        assert p1["focus_feature"] == "CXCL12_CXCR4"
        assert p1["delta_midpoint"] == 0.0
        assert p1["use_fixed_aspect"] is True
        assert p1["flip_y"] is False
        assert p1["has_padj"] is True and p1["n_sig_spots"] > 0
        assert p1["n_spots"] == 120


def test_2_extreme_non_isotropic_slice_and_flip_y() -> None:
    with tempfile.TemporaryDirectory(prefix="test_vc_t5_2_") as tmp_s:
        tmp = Path(tmp_s)
        d2 = tmp / "d_aspect"
        d2.mkdir()
        rng = np.random.default_rng(7)
        xs = np.linspace(0.0, 1000.0, 25)
        ys = np.linspace(0.0, 120.0, 4)
        rows = []
        idx = 0
        for y in ys:
            for x in xs:
                tgt = "T_Cell_Edge" if x > 700 else "Stroma_Strip"
                src = "Stroma_Strip" if x > 550 else tgt
                for feat in ("CXCL12_CXCR4", "TGFB1_TGFBR1"):
                    base = float(rng.uniform(0.04, 0.15))
                    delta = float(-0.08 if (feat == "CXCL12_CXCR4" and x > 650) else rng.uniform(-0.02, 0.04))
                    rows.append({
                        "spot_or_cell_id": f"S_{idx:03d}",
                        "perturbation": "KO_STRIP",
                        "source_cell_type": src,
                        "target_cell_type": tgt,
                        "spatial_x": x,
                        "spatial_y": y,
                        "feature_or_lr": feat,
                        "baseline_score": base,
                        "perturbed_score": base + delta,
                        "delta_score": delta,
                        "p_adj": 0.01 if abs(delta) > 0.05 else 0.45,
                    })
                idx += 1
        pd.DataFrame(rows).to_csv(d2 / CSV_NAME, index=False)
        o2 = tmp / "out_aspect"
        r2, _ = _run(d2, o2, {"dpi": 150}, extra_args=["--flip_y", "true", "--feature", "TGFB1_TGFBR1"])
        assert r2.returncode == 0, f"Extreme aspect render failed: {r2.stderr}"
        p2 = json.loads((o2 / "params_used.json").read_text(encoding="utf-8"))
        assert p2["use_fixed_aspect"] is True and p2["aspect_ratio"] < 0.2
        assert p2["flip_y"] is True
        assert p2["focus_feature"] == "TGFB1_TGFBR1"
        # Verify physical units from the two rendered panel backgrounds, not just JSON.
        def check_frames(out, params):
            with Image.open(out / "figure.png") as im:
                bg = np.all(np.asarray(im.convert("RGB")) == [250, 251, 253], axis=2)
            xs = np.flatnonzero(bg.sum(axis=0) > 0.1 * bg.shape[0])
            # Dense point columns interrupt the background by a few pixels at 150 dpi.
            boxes = np.split(xs, np.flatnonzero(np.diff(xs) > 0.01 * bg.shape[1]) + 1)
            assert len(boxes) == 2
            scales = []
            for box in boxes:
                ys = np.flatnonzero(bg[:, box].sum(axis=1) > 0.1 * len(box))
                scales.extend([np.ptp(box) / np.ptp(params["equal_box_xlim"]),
                               np.ptp(ys) / np.ptp(params["equal_box_ylim"])])
            assert max(scales) / min(scales) < 1.015, scales

        check_frames(o2, p2)
        df = pd.read_csv(d2 / CSV_NAME)
        df[["spatial_x", "spatial_y"]] = df[["spatial_y", "spatial_x"]]
        df.to_csv(d2 / CSV_NAME, index=False)
        tall = tmp / "tall"
        result, _ = _run(d2, tall, {"dpi": 150})
        assert result.returncode == 0, result.stderr
        params = json.loads((tall / "params_used.json").read_text(encoding="utf-8"))
        assert params["use_fixed_aspect"] and not params["flip_y"]
        check_frames(tall, params)


def test_3_missing_optional_columns_padj_and_method_id() -> None:
    with tempfile.TemporaryDirectory(prefix="test_vc_t5_3_") as tmp_s:
        tmp = Path(tmp_s)
        d3 = _copy_ex(tmp / "d_noopt")
        df3 = pd.read_csv(d3 / CSV_NAME).drop(columns=["p_adj", "method_id"])
        df3.to_csv(d3 / CSV_NAME, index=False)
        o3 = tmp / "out_noopt"
        r3, _ = _run(d3, o3, {"dpi": 150})
        assert r3.returncode == 0, f"Missing optional columns failed: {r3.stderr}"
        p3 = json.loads((o3 / "params_used.json").read_text(encoding="utf-8"))
        assert p3["has_padj"] is False
        assert p3["method_id"] is None
        assert p3["n_sig_spots"] == 0 and p3["n_sig_pairs"] == 0


def test_4_single_feature_and_single_cell_pair() -> None:
    with tempfile.TemporaryDirectory(prefix="test_vc_t5_4_") as tmp_s:
        tmp = Path(tmp_s)
        d4 = tmp / "d_single"
        d4.mkdir()
        df4 = pd.read_csv(EXAMPLE_DIR / CSV_NAME)
        df4 = df4[
            (df4["feature_or_lr"] == "CXCL12_CXCR4")
            & (df4["source_cell_type"] == "CAF_Stroma")
            & (df4["target_cell_type"] == "T_Cell_Border")
        ].copy()
        assert len(df4) >= 5
        df4.to_csv(d4 / CSV_NAME, index=False)
        o4 = tmp / "out_single"
        r4, _ = _run(d4, o4, {"dpi": 150})
        assert r4.returncode == 0, f"Single feature/pair render failed: {r4.stderr}"
        p4 = json.loads((o4 / "params_used.json").read_text(encoding="utf-8"))
        assert p4["n_features_total"] == 1 and p4["n_pairs_total"] == 1
        assert (o4 / "figure.png").stat().st_size > 10_000


def test_5_all_zero_delta_score_no_div_by_zero() -> None:
    with tempfile.TemporaryDirectory(prefix="test_vc_t5_5_") as tmp_s:
        tmp = Path(tmp_s)
        d5 = _copy_ex(tmp / "d_zero")
        df5 = pd.read_csv(d5 / CSV_NAME)
        df5["perturbed_score"] = df5["baseline_score"]
        df5["delta_score"] = 0.0
        df5["p_adj"] = 1.0
        df5.to_csv(d5 / CSV_NAME, index=False)
        o5 = tmp / "out_zero"
        r5, _ = _run(d5, o5, {"dpi": 150})
        assert r5.returncode == 0, f"All-zero delta_score failed: {r5.stderr}"
        p5 = json.loads((o5 / "params_used.json").read_text(encoding="utf-8"))
        assert p5["all_zero_delta"] is True
        assert p5["delta_symmetric_limit_slice"] > 0.0
        assert p5["delta_symmetric_limit_matrix"] > 0.0
        assert p5["delta_midpoint"] == 0.0


def test_6_negative_guards_missing_col_empty_nonfinite() -> None:
    with tempfile.TemporaryDirectory(prefix="test_vc_t5_6_") as tmp_s:
        tmp = Path(tmp_s)

        # 6a. Missing required column
        d6a = _copy_ex(tmp / "d_miss")
        pd.read_csv(d6a / CSV_NAME).drop(columns=["delta_score"]).to_csv(d6a / CSV_NAME, index=False)
        r6a, _ = _run(d6a, tmp / "out_miss", {"dpi": 150})
        assert r6a.returncode != 0 and "delta_score" in (r6a.stderr + r6a.stdout)

        # 6b. Empty table
        d6b = tmp / "d_empty"
        d6b.mkdir()
        pd.read_csv(EXAMPLE_DIR / CSV_NAME).iloc[0:0].to_csv(d6b / CSV_NAME, index=False)
        r6b, _ = _run(d6b, tmp / "out_empty", {"dpi": 150})
        assert r6b.returncode != 0

        # 6c. Non-finite spatial_x
        d6c = _copy_ex(tmp / "d_nan")
        df6c = pd.read_csv(d6c / CSV_NAME)
        df6c.loc[0, "spatial_x"] = np.nan
        df6c.to_csv(d6c / CSV_NAME, index=False)
        r6c, _ = _run(d6c, tmp / "out_nan", {"dpi": 150})
        assert r6c.returncode != 0 and "Non-finite" in (r6c.stderr + r6c.stdout)

        # 6d. Unknown style key rejected
        r6d, _ = _run(EXAMPLE_DIR, tmp / "out_bad_style", {"unknown_key_xyz": 1})
        assert r6d.returncode != 0


def test_7_padj_present_but_zero_significant_spots_celcomen_regime() -> None:
    """Mirrors real Celcomen 400-row CSV where p_adj is finite (>=0.19) and 0 spots pass FDR<0.05."""
    with tempfile.TemporaryDirectory(prefix="test_vc_t5_7_") as tmp_s:
        tmp = Path(tmp_s)
        d7 = _copy_ex(tmp / "d_nosig")
        df7 = pd.read_csv(d7 / CSV_NAME)
        df7["p_adj"] = np.clip(df7["p_adj"] + 0.20, 0.19, 1.0)
        df7.to_csv(d7 / CSV_NAME, index=False)
        o7 = tmp / "out_nosig"
        r7, _ = _run(d7, o7, {"dpi": 150})
        assert r7.returncode == 0, f"Zero-sig p_adj regime failed: {r7.stderr}"
        p7 = json.loads((o7 / "params_used.json").read_text(encoding="utf-8"))
        assert p7["has_padj"] is True
        assert p7["n_sig_spots"] == 0 and p7["n_sig_pairs"] == 0


def test_8_permutation_invariance_determinism_and_hygiene() -> None:
    with tempfile.TemporaryDirectory(prefix="test_vc_t5_8_") as tmp_s:
        tmp = Path(tmp_s)
        d8 = _copy_ex(tmp / "d_perm")
        df8 = pd.read_csv(d8 / CSV_NAME).sample(frac=1.0, random_state=123).reset_index(drop=True)
        df8 = df8[list(reversed(df8.columns.tolist()))]
        df8.to_csv(d8 / CSV_NAME, index=False)

        o8a, o8b = tmp / "out_a", tmp / "out_b"
        ra, _ = _run(EXAMPLE_DIR, o8a, {"dpi": 150})
        rb, _ = _run(d8, o8b, {"dpi": 150})
        assert ra.returncode == 0 and rb.returncode == 0
        assert (o8a / "params_used.json").read_text(encoding="utf-8") == (o8b / "params_used.json").read_text(encoding="utf-8")
        ima = np.asarray(Image.open(o8a / "figure.png").convert("RGB"), dtype=int)
        imb = np.asarray(Image.open(o8b / "figure.png").convert("RGB"), dtype=int)
        assert float(np.mean(np.abs(ima - imb))) == 0.0

        # Zero drive-letter leaks + zero inline statistical hypothesis tests
        pat = re.compile(r"(?<![A-Za-z0-9_])[A-Za-z]:[/\\]")
        for fp in (TPL_DIR / "spec.json", TPL_DIR / "runtime.json", RENDER_R, EXAMPLE_DIR / CSV_NAME, o8a / "params_used.json", o8a / "figure.svg"):
            hits = pat.findall(fp.read_text(encoding="utf-8", errors="ignore"))
            assert not hits, f"Drive-letter path leak {hits} in {fp.name}"

        src = RENDER_R.read_text(encoding="utf-8")
        for fn_ban in ("wilcox.test", "t.test", "cor.test", "chisq.test", "fisher.test", "kruskal.test", "p.adjust("):
            assert fn_ban not in src, f"Forbidden inline stat test '{fn_ban}' found in render.R"


def main() -> int:
    tests = [
        test_1_default_example_render,
        test_2_extreme_non_isotropic_slice_and_flip_y,
        test_3_missing_optional_columns_padj_and_method_id,
        test_4_single_feature_and_single_cell_pair,
        test_5_all_zero_delta_score_no_div_by_zero,
        test_6_negative_guards_missing_col_empty_nonfinite,
        test_7_padj_present_but_zero_significant_spots_celcomen_regime,
        test_8_permutation_invariance_determinism_and_hygiene,
    ]
    for fn in tests:
        t0 = time.perf_counter()
        fn()
        print(f"PASS  {fn.__name__} ({time.perf_counter() - t0:.2f}s)")
    print(f"ALL_TESTS_PASSED ({len(tests)}/{len(tests)})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
