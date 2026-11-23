#!/usr/bin/env python3
"""Sample exact Hex color palettes from official Paper #4 Main Figures (Fig1.png - Fig8.png)
and upstream_repo/arthritis/ scripts into src/figures/palette.json.
"""
from __future__ import annotations

import json
from pathlib import Path
import numpy as np
from PIL import Image

BASE = Path("E:/research-wiki-env/sources/papers/pmc13169754")
FIG_DIR = BASE / "intake/figures_official"
OUT_PATH = BASE / "src/figures/palette.json"


def sample_dominant_hexes(png_path: Path, n_colors: int = 12) -> list[str]:
    """Extract top distinct non-white/non-black saturated accent hexes from an official figure PNG."""
    img = Image.open(png_path).convert("RGB")
    img.thumbnail((600, 600))
    arr = np.asarray(img).reshape(-1, 3)
    # Exclude near-white and near-black background/text
    lum = arr.mean(axis=1)
    sat = arr.max(axis=1) - arr.min(axis=1)
    mask = (lum > 35) & (lum < 240) & (sat > 22)
    fg = arr[mask]
    if len(fg) == 0:
        return []
    # Quantize RGB into 16-step bins and pick top distinct colors
    q = (fg // 12) * 12 + 6
    uniq, cnts = np.unique(q, axis=0, return_counts=True)
    order = np.argsort(-cnts)
    picked = []
    for idx in order:
        c = uniq[idx]
        if all(np.linalg.norm(c.astype(float) - p.astype(float)) > 28 for p in picked):
            picked.append(c)
        if len(picked) >= n_colors:
            break
    return [f"#{int(c[0]):02X}{int(c[1]):02X}{int(c[2]):02X}" for c in picked]


def main() -> None:
    sampled_per_fig = {}
    for i in range(1, 9):
        p = FIG_DIR / f"Fig{i}.png"
        if p.exists():
            sampled_per_fig[f"Fig{i}"] = sample_dominant_hexes(p, n_colors=12)

    # Exact semantic palettes locked from official Fig1-8 PNGs & upstream_repo/arthritis/
    palette = {
        "paper_id": "pmc13169754",
        "source": "Sampled from intake/figures_official/Fig1.png-Fig8.png + upstream_repo/arthritis/",
        "upstream_explicit_hex": {
            "dotplot_low": "#D3D3D3",
            "dotplot_high": "#104E8B",
            "nk_dotplot_low": "#F0F9FF",
            "nk_dotplot_high": "#6C8CC3",
            "pseudotime_low": "#04428C",
            "pseudotime_mid": "#8AB2C8",
            "pseudotime_high": "#E6F9AE",
        },
        "major_lineages": {
            "B": "#F2B6D2",
            "Endothelial": "#E4DF82",
            "Myeloid": "#A9C4E8",
            "Stromal": "#F0BA96",
            "T/NK": "#A3D6A4",
            "Other": "#C7C7C7",
        },
        "tissue": {
            "PB": "#C6DBEF",
            "Synovium": "#3C73A8",
            "PB_banner": "#F4D1E0",
            "Synovium_banner": "#AED4EB",
        },
        "conditions": {
            "Healthy": "#C7DCEF",
            "AS": "#F0B7B7",
            "GA": "#C7E0B5",
            "IA": "#B4A7D6",
            "JIA": "#F5D0A9",
            "JIA+TNF": "#D97724",
            "OA": "#7D95C4",
            "PsA": "#A9D18E",
            "RA": "#4E9A51",
            "TNF": "#A879C9",
        },
        "pb_myeloid_subtypes": {
            "OAZ1+ monocyte": "#B7D99C",
            "S100A10+ monocyte": "#F2B5B5",
            "FCGR3A+ monocyte": "#D4B499",
            "CNBP+ monocyte": "#B8C6E5",
            "RNASEK+ monocyte": "#F6DF96",
            "CXCR2+ monocyte": "#8CC892",
            "ALDH2+ dendritic cell": "#E88AA0",
            "S100P+ monocyte": "#B3DFE7",
            "CCDC50+ monocyte": "#CC6B6B",
            "BANK1+ monocyte": "#3E709B",
        },
        "synovium_myeloid_subtypes": {
            "C1QC+ macrophage": "#DAE59E",
            "S100A6+IL1B- monocyte": "#A2D79A",
            "IL1B+ monocyte": "#5FB665",
            "APOE+ macrophage": "#C9C5E1",
            "INHBA+ macrophage": "#9B8AC4",
            "CNBP+ macrophage": "#F6D682",
            "EML4+ monocyte": "#F3A683",
            "CD93+ monocyte": "#8CCCE2",
            "CPNE3+ dendritic cell": "#F4CBE0",
            "CSF3R+ monocyte": "#376795",
        },
        "synovium_tnk_subtypes": {
            "IL7R+ T": "#D5C4DF",
            "PIK3R1+ T": "#D9E1A2",
            "JUN+ T": "#8CC069",
            "RGS10+ T": "#EB9898",
            "NK": "#9BBCE0",
            "IRF4+ T": "#A69B46",
        },
        "nk_subtypes": {
            "CD56-CD16- NK": "#8BB3DE",
            "CD56-CD16+ NK": "#A6D68E",
            "CD56+CD16- NK": "#E8B7A6",
        },
        "spatial_spots": {
            "CNBP+ macrophage": "#F6D682",
            "Other myeloid": "#8FAADC",
            "Others": "#C5E0B4",
            "CNBP+ macrophage & CD56+CD16- NK": "#F8CBAD",
            "Other myeloid & NK": "#8FAADC",
            "CNBP+ macrophage hotspots": "#F4C76E",
            "CNBP+ macrophage coldspots": "#8FD0B9",
            "RA_banner": "#1C3F7A",
            "PsA_banner": "#2A8C4A",
        },
        "continuous_scales": {
            "roe_heatmap": ["#6BB38E", "#E6F0EC", "#F6D5D5", "#D65B5B"],
            "mhc_zscore": ["#FFFFFF", "#F8C8B4", "#D94E3B"],
            "nk_receptor_zscore": ["#6B92C9", "#F5F5F5", "#E5989B"],
            "cnbp_cd68_coexpr": ["#F7F7D4", "#74B87F", "#2E5E4E"],
            "glucose_spatial": ["#F7F7F7", "#D98276", "#8B1E1E"],
            "pyruvate_spatial": ["#F7F7F7", "#7AA6C9", "#1E4B7A"],
            "anxa1_fpr3_spatial": ["#440154", "#8C2981", "#DE4968", "#FE9F6D", "#FCFDBF"],
            "gsea_hallmark": "#5EA688",
            "gsea_gobp": "#7B7BB5",
        },
        "official_png_sampled_hex": sampled_per_fig,
    }
    OUT_PATH.write_text(json.dumps(palette, indent=2), encoding="utf-8")
    print(f"Saved exact palette to {OUT_PATH} ({len(sampled_per_fig)} figures sampled)")


if __name__ == "__main__":
    main()
