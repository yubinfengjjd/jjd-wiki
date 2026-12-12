"""Acceptance checks. SLICE_REVIEW optionally supplies frozen inputs/{demo,real,wide,tall}."""
import json
import os
from pathlib import Path

import numpy as np
import pandas as pd
import pymupdf
import pytest
from PIL import Image

from test_spatial_perturbation_comm_dualslice import CSV_NAME, EXAMPLE_DIR, _run

ROOT = Path(os.environ["SLICE_REVIEW"]) if os.getenv("SLICE_REVIEW") else None
CASES = ("demo", "real", "wide", "tall") if ROOT else ("demo",)


def source(name):
    return ROOT / "inputs" / name if ROOT else EXAMPLE_DIR


@pytest.mark.parametrize("bad", ["-1", "1.001", "oops", "NaN", "Inf", "-Inf", "TRUE"])
def test_invalid_before_selection(tmp_path, bad):
    lines = (source("real") / CSV_NAME).read_text(encoding="utf-8-sig").splitlines()
    header, row = lines[0].split(","), lines[1].split(",")
    row[header.index("p_adj")] = bad
    if bad != "-1":
        row[header.index("perturbation")] = "zzz_unselected"
    lines[1] = ",".join(row)
    (tmp_path / CSV_NAME).write_text("\n".join(lines) + "\n", encoding="utf-8")
    out = tmp_path / "out"
    result, _ = _run(tmp_path, out)
    if result.returncode == 0:
        p = json.loads((out / "params_used.json").read_text())
        pytest.fail(f"{bad} accepted: rings={p['n_sig_spots']} stars={p['n_sig_pairs']}")
    assert "p_adj" in result.stderr and not out.exists(), result.stderr


@pytest.mark.parametrize("values", [["", "NA", " "], ["0", "1", "0.05", "", "NA"]])
def test_missing_and_endpoints(tmp_path, values):
    df = pd.read_csv(EXAMPLE_DIR / CSV_NAME)
    df["p_adj"] = ""
    df.loc[df.index[df.feature_or_lr.eq("CXCL12_CXCR4")][:len(values)], "p_adj"] = values
    df.to_csv(tmp_path / CSV_NAME, index=False)
    result, _ = _run(tmp_path, tmp_path / "out")
    assert result.returncode == 0, result.stderr
    p = json.loads((tmp_path / "out/params_used.json").read_text())
    assert p["has_padj"] == ("0" in values)
    assert p["n_sig_spots"] == p["n_sig_pairs"] == int("0" in values)


def frames(rgb):
    bg = (rgb[:, :, 0] == 250) & (rgb[:, :, 1] == 251) & (rgb[:, :, 2] == 253)
    xs = np.flatnonzero(bg.sum(axis=0) > 0.08 * len(bg))
    groups = np.split(xs, np.flatnonzero(np.diff(xs) > 0.01 * rgb.shape[1]) + 1)
    assert len(groups) == 2
    for xs in groups:
        ys = np.flatnonzero(bg[:, xs].sum(axis=1) > 0.08 * len(xs))
        yield (xs.min(), ys.min(), xs.max(), ys.max())


def centers(box, df, p):
    x, y, r, b = box
    x0, x1 = p["equal_box_xlim"]
    y0, y1 = p["equal_box_ylim"]
    u = (df.spatial_x.to_numpy() - x0) / (x1 - x0)
    v = (df.spatial_y.to_numpy() - y0) / (y1 - y0)
    return x + u * (r-x), y + (v if p["flip_y"] else 1-v) * (b-y)


def check_geometry(rgb, boxes, df, p, tol):
    scales = []
    for i, box in enumerate(boxes):
        x, y, r, b = box
        scales.extend([(r-x)/np.ptp(p["equal_box_xlim"]), (b-y)/np.ptp(p["equal_box_ylim"])])
        u, v = centers(box, df, p)
        radius = (p["spot_size_effective"] + 1.2) * rgb.shape[1] / (25.4 * p["style_effective"]["width_in"]) / 2
        assert min((u-x).min(), (r-u).min(), (v-y).min(), (b-v).min()) > radius
        colors = rgb[np.rint(v).astype(int), np.rint(u).astype(int)].astype(float)
        metric = colors[:, 0] - colors[:, 2] if i else -colors[:, 1]
        expected = df.delta_score if i else df.baseline_score
        assert np.corrcoef(metric, expected)[0, 1] > .96, (i, np.corrcoef(metric, expected))
        if not i:
            assert metric.argmax() == expected.to_numpy().argmax()
    assert max(scales) / min(scales) < 1 + tol


def audit(name, out):
    df = pd.read_csv(source(name) / CSV_NAME)
    p = json.loads((out / "params_used.json").read_text())
    assert p["flip_y"] == (name == "wide") and p["use_fixed_aspect"]
    spots = df[df.feature_or_lr == p["focus_feature"]]
    assert p["focus_feature"] == "CXCL12_CXCR4"
    with pymupdf.open(out / "figure.pdf") as doc:
        page = doc[0]
        paths = page.get_drawings()
        boxes = [a["rect"] for a in paths if a["fill"] and abs(a["fill"][0]-.98) < .002 and a["rect"].width > 70]
        assert len(boxes) == 2
        u, v = centers(boxes[0], spots, p)
        radius = p["spot_size_effective"] * 72 / 25.4 / 2
        hits = []
        for word in page.get_text("words"):
            label = pymupdf.Rect(word[:4])
            if not boxes[0].intersects(label):
                continue
            assert boxes[0].contains(label)
            for x, y, sid in zip(u, v, spots.spot_or_cell_id):
                if pymupdf.Rect(x-radius, y-radius, x+radius, y+radius).intersects(label):
                    hits.append((word[4], sid))
        assert not hits, hits
        pix = page.get_pixmap(matrix=pymupdf.Matrix(3, 3))
        rgb = np.frombuffer(pix.samples, np.uint8).reshape(pix.height, pix.width, 3)
        check_geometry(rgb, [np.array(list(b))*3 for b in boxes], spots, p, .001)
        with Image.open(out / "figure.png") as im:
            rgb = np.asarray(im.convert("RGB"))
        check_geometry(rgb, list(frames(rgb)), spots, p, .015)
        rings = [a for a in paths if a["type"] == "fs" and a["width"] > 1.5 and boxes[1].contains(a["rect"])]
        stars = [w for w in page.get_text("words") if w[4] == "*" and w[0] > boxes[1].x1]
        assert len(rings) == p["n_sig_spots"] == spots.p_adj.lt(.05).sum()
        groups = df.groupby(["source_cell_type", "target_cell_type", "feature_or_lr"]).p_adj
        assert len(stars) == p["n_sig_pairs"] == groups.min().lt(.05).sum()
        # Match every ring and star to its actual position, including the 1/12 cell.
        bx, by = centers(boxes[1], spots, p)
        for a in rings:
            b = a["rect"]
            distance = np.hypot(bx - (b.x0+b.x1)/2, by - (b.y0+b.y1)/2)
            assert distance.min() < .1 and spots.p_adj.iloc[distance.argmin()] < .05
        matrix = max((a["rect"] for a in paths if a["type"] == "s" and a["rect"].height > 80 and a["rect"].width > 120),
                     key=lambda rect: rect.x0)
        assert matrix.width > 120
        pairs, features = p["pairs_displayed"], p["features_displayed"]
        for (src, tgt, feat), minimum in groups.min().items():
            ix = features.index(feat)
            iy = pairs.index(f"{src} -> {tgt}")
            cx = matrix.x0 + (ix+.62)*matrix.width/(len(features)+.24)
            cy = matrix.y0 + (iy+.62)*matrix.height/(len(pairs)+.24)
            marked = any(abs((w[0]+w[2])/2-cx) < 1 and abs((w[1]+w[3])/2-cy) < 4 for w in stars)
            assert marked == (minimum < .05), (src, tgt, feat, minimum)
        if name == "demo":
            cell = groups.get_group(("CAF_Stroma", "Tumor_Core", "CXCL12_CXCR4"))
            assert (cell.lt(.05).sum(), len(cell), len(rings), len(stars)) == (1, 12, 41, 8)
        if name == "real":
            assert not rings and not stars
        text = " ".join(page.get_text().split())
        assert "upstream p_adj < 0.05" in text and "not a test of the mean" in text
        print(name, "spots", len(spots), "peak", spots.loc[spots.baseline_score.idxmax(), "spot_or_cell_id"],
              "rings", len(rings), "stars", len(stars), "label hits", hits)


@pytest.mark.parametrize("name", CASES)
def test_render_geometry_and_repeat(name, tmp_path):
    out = tmp_path / name
    for dest in (out, tmp_path / "repeat"):
        result, _ = _run(source(name), dest, extra_args=["--flip_y"] if name == "wide" else [])
        assert result.returncode == 0, result.stderr
        audit(name, dest)
    for fn in ("figure.png", "params_used.json"):
        assert (out / fn).read_bytes() == (tmp_path / "repeat" / fn).read_bytes()
    with pymupdf.open(out / "figure.pdf") as a, pymupdf.open(tmp_path / "repeat/figure.pdf") as b:
        assert a[0].get_pixmap().samples == b[0].get_pixmap().samples
