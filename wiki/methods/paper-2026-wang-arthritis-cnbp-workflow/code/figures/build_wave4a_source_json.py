#!/usr/bin/env python3
"""
Generate machine-verifiable figures/sfig08_source.json, sfig09_source.json, sfig13_source.json for Wave 4A.
Computes live SHA-256 digests and size_bytes of every frozen input, panel script, rendered PDF/PNG, and companion notes file.
Zero hardcoded local paths.
"""
from __future__ import annotations

import hashlib
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path
import pymupdf


def resolve_root() -> Path:
    env = os.environ.get("PAPER_ROOT", "").strip()
    if env and Path(env).is_dir():
        return Path(env).resolve()
    return Path(__file__).resolve().parents[2]


def sha256_file(path: Path) -> dict:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return {"sha256": h.hexdigest(), "size_bytes": path.stat().st_size}


def file_ref(root: Path, rel_path: str) -> dict:
    p = root / rel_path
    if not p.exists():
        raise FileNotFoundError(f"Missing provenance file: {p}")
    return {"path": rel_path.replace("\\", "/"), **sha256_file(p)}


def pdf_meta(path: Path) -> dict:
    doc = pymupdf.open(str(path))
    pg = doc[0]
    fonts = sorted({f[3] for f in pg.get_fonts()})
    res = {
        "pages": len(doc),
        "width_in": round(pg.rect.width / 72.0, 4),
        "height_in": round(pg.rect.height / 72.0, 4),
        "embedded_fonts": fonts,
    }
    doc.close()
    return res


def main() -> None:
    root = resolve_root()
    now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    cache: dict[str, dict] = {}

    def ref(rel: str) -> dict:
        k = rel.replace("\\", "/")
        if k not in cache:
            cache[k] = file_ref(root, k)
        return cache[k]

    common_meta = {
        "paper_id": "2026-wang-arthritis-cnbp",
        "pmid_or_pmc": "PMC13169754",
        "journal": "Journal of Translational Medicine (2026) 24:673",
        "wave": "wave4a",
        "generated_utc": now_iso,
        "panel_data_contract": ref("01_analysis/panel_data_contract.yaml"),
        "panel_spec_wave4": ref("src/figures/panel_spec_wave4.yaml"),
        "wave4_crop_manifest": ref("review/orig_panels/wave4_crop_manifest.json"),
        "cohort_scope_freeze": "e1286 frozen 12-cohort discovery atlas + public GSE228972 PsA Visium & GSE225731 bulk (SDY2213, E-MTAB-11611, E-MTAB-6141 excluded per Gate 1 Option B)",
        "scale_factor": 1.000000,
        "strict_zero_new_stats": True,
        "canvas_purity_iron_law_7a": "Zero uninvited grey QA disclaimers on figure canvas; all caveats/gaps documented in companion_notes and this source.json.",
    }

    payloads = {
        "sfig08": {
            "figure_id": "sfig08",
            "original_figure": "Supplementary Fig. 8 (A-D)",
            "compositor": ref("src/figures/compose_sfig08.py"),
            "companion_notes": ref("runs/sfig08_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/sfig08.pdf"), **pdf_meta(root / "figures" / "sfig08.pdf")},
                "png": ref("figures/sfig08.png"),
                "side_by_side": ref("review/sfig08_side_by_side.png"),
                "contact_sheet": ref("review/panels/sfig08_contact_sheet.png"),
            },
            "excluded_slots": {
                "SDY2213_RA_4_slides": {
                    "status": "excluded_gated_access",
                    "reason": "ImmPort SDY2213 login-gated RA Visium slides (RA3A, RA3B, RA6A, RA6B) excluded per Gate 1 Option B; public GSE228972 PsA slides (GSM7146857, GSM7146858) replicated compactly.",
                }
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/sfig08/sfig08_A.R"),
                    "panel_pdf": ref("runs/panels/sfig08/sfig08_A.pdf"),
                    "inputs": [ref("data_small/s13_visium_spots_spatial_ssgsea.tsv.gz")],
                    "columns_or_pathways": ["GSM7146858 & GSM7146857: Cell2location 3-group spatial map, MYC & ENO1 descriptive boxplots, Glucose (HALLMARK_GLYCOLYSIS) & Pyruvate (REACTOME_PYRUVATE) spatial ssGSEA"],
                    "statistical_method": "Verified horizontal Visium orientation (x=-spatial_y, y=-spatial_x); descriptive boxplots with zero inline statistical test calls.",
                    "status": "replicated_full_psa_2slides_descriptive",
                },
                "B": {
                    "script": ref("src/panels/sfig08/sfig08_B.R"),
                    "panel_pdf": ref("runs/panels/sfig08/sfig08_B.pdf"),
                    "inputs": [ref("data_small/s13_visium_spots_spatial_ssgsea.tsv.gz")],
                    "columns_or_pathways": ["GSM7146857 & GSM7146858: expr_PKM, expr_LDHA boxplots; ssgsea_HALLMARK_GLYCOLYSIS & ssgsea_REACTOME_PYRUVATE vertical half-violin rainclouds"],
                    "statistical_method": "L1 native ggplot2::geom_boxplot + gghalves::geom_half_violin with single shared bottom legend and zero inline statistical test calls.",
                    "status": "replicated_full_psa_2slides_descriptive",
                },
                "C": {
                    "script": ref("src/panels/sfig08/sfig08_C.R"),
                    "panel_pdf": ref("runs/panels/sfig08/sfig08_C.pdf"),
                    "inputs": [
                        ref("data_small/dorothea_viper_nes.rds"),
                    ],
                    "columns_or_pathways": ["Synovium_Myeloid sfig8c_nes_none unscaled MYC normalized enrichment score across all 8 subclusters (n=42,634 cells); pure descriptive distribution with zero cross-source P overlay (standardized VIPER MYC test in s9_tf_extended_viper.tsv reported separately)"],
                    "statistical_method": "L1 native ggplot2::geom_boxplot (outlier.shape=NA) presenting native unscaled sfig8c_nes_none distribution with zero inline stat calls and zero cross-source P-value splicing.",
                    "status": "replicated_full_unscaled_descriptive",
                },
                "D": {
                    "script": ref("src/panels/sfig08/sfig08_D.R"),
                    "panel_pdf": ref("runs/panels/sfig08/sfig08_D.pdf"),
                    "inputs": [ref("runs/s9_myc_hypergeom.json")],
                    "columns_or_pathways": ["MYC targets (320) vs Metabolic CNBP+ DEGs (28), overlap=5 (LDHA, LDHB, PKM, TXN, UBA52), universe=11,530, frozen phyper P=0.000927"],
                    "statistical_method": "Proportional borderless ellipse Venn diagram bound directly to frozen runs/s9_myc_hypergeom.json (0 inline stat tests).",
                    "status": "replicated_frozen_combined_metabolic_hypergeom",
                },
            },
        },
        "sfig09": {
            "figure_id": "sfig09",
            "original_figure": "Supplementary Fig. 9 (A computable; B/C excluded Gate 1)",
            "compositor": ref("src/figures/compose_sfig09.py"),
            "companion_notes": ref("runs/sfig09_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/sfig09.pdf"), **pdf_meta(root / "figures" / "sfig09.pdf")},
                "png": ref("figures/sfig09.png"),
                "side_by_side": ref("review/sfig09_side_by_side.png"),
                "contact_sheet": ref("review/panels/sfig09_contact_sheet.png"),
            },
            "excluded_slots": {
                "B": {
                    "status": "excluded_external_unavailable",
                    "reason": "E-MTAB-11611 RAW FASTQ-only cohort excluded per Gate 1 Option B (01_analysis/panel_data_contract.yaml).",
                },
                "C": {
                    "status": "excluded_external_unavailable",
                    "reason": "E-MTAB-6141 RAW FASTQ-only cohort excluded per Gate 1 Option B (01_analysis/panel_data_contract.yaml).",
                },
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/sfig09/sfig09_A.R"),
                    "panel_pdf": ref("runs/panels/sfig09/sfig09_A.pdf"),
                    "inputs": [ref("data_small/s12_lm_forest.tsv")],
                    "columns_or_pathways": ["GSE225731 (age+gender adjusted lm): VASM (n=67, beta=34.61, P=0.529), SJC28 (n=74, beta=30.03, P=0.0025), TJC28 (n=74, beta=33.88, P=0.0070), DAS28CRP (n=66, beta=3.03, P=0.253)"],
                    "statistical_method": "L1 native horizontal 95% CI forest plot reading frozen beta/CI/P/FDR directly from s12_lm_forest.tsv (0 inline stat tests).",
                    "status": "replicated_full_gse225731",
                }
            },
        },
        "sfig13": {
            "figure_id": "sfig13",
            "original_figure": "Supplementary Fig. 13 (A-C)",
            "compositor": ref("src/figures/compose_sfig13.py"),
            "companion_notes": ref("runs/sfig13_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/sfig13.pdf"), **pdf_meta(root / "figures" / "sfig13.pdf")},
                "png": ref("figures/sfig13.png"),
                "side_by_side": ref("review/sfig13_side_by_side.png"),
                "contact_sheet": ref("review/panels/sfig13_contact_sheet.png"),
            },
            "excluded_slots": {
                "SDY2213_RA_4_slides": {
                    "status": "excluded_gated_access",
                    "reason": "ImmPort SDY2213 login-gated 4 RA Visium slides (RA3A, RA3B, RA6A, RA6B) excluded per Gate 1 Option B.",
                }
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/sfig13/sfig13_A.R"),
                    "panel_pdf": ref("runs/panels/sfig13/sfig13_A.pdf"),
                    "inputs": [ref("data_small/s13_visium_spots_c2l.tsv.gz")],
                    "columns_or_pathways": ["GSM7146857 & GSM7146858: c2l_Other_TNK (honestly labeled Other T/NK, containing IL7R+ T) & c2l_RGS10_pos_T (RGS10+ T)"],
                    "statistical_method": "Verified horizontal Visium orientation (x=-spatial_y, y=-spatial_x, coord_fixed=1) matching JTM SFig 13A palette and slim vertical right colorbars.",
                    "status": "replicated_full_psa_2slides_honest_tnk_label",
                },
                "B": {
                    "script": ref("src/panels/sfig13/sfig13_B.R"),
                    "panel_pdf": ref("runs/panels/sfig13/sfig13_B.pdf"),
                    "inputs": [
                        ref("data_small/s14_spottedpy_native_distances_raw.tsv"),
                        ref("data_small/s14_spottedpy_distances.tsv"),
                    ],
                    "columns_or_pathways": ["Native SpottedPy 0.1.3 hotspot-vs-coldspot minimum distances (GSM7146857 & GSM7146858) for CD56+CD16- NK hotspots & ANXA1_FPR3 hotspots + frozen Wilcoxon P"],
                    "statistical_method": "L1 native gghalves::geom_half_violin + median/IQR reading exact frozen wilcox_p from s14_spottedpy_distances.tsv (0 inline stat tests).",
                    "status": "replicated_full_psa_2slides",
                },
                "C": {
                    "script": ref("src/panels/sfig13/sfig13_C.R"),
                    "panel_pdf": ref("runs/panels/sfig13/sfig13_C.pdf"),
                    "inputs": [
                        ref("data_small/s14_perm_1000_null.tsv.gz"),
                        ref("runs/s14_perm_1000_summary.json"),
                    ],
                    "columns_or_pathways": ["1,000x spatial permutation null histograms (null_3group_std) for ANXA1_FPR3 co-localization difference: GSM7146857 (diff=+0.091, P_std=0.073, P_torus=0.200) & GSM7146858 (diff=-0.116, P_std=0.937, P_torus=0.791)"],
                    "statistical_method": "L1 native ggplot2::geom_histogram + geom_vline bound directly to frozen 1,000x permutation null & summary receipt (0 inline stat tests).",
                    "status": "replicated_full_psa_2slides_honest_nonsig_perm",
                },
            },
        },
    }

    selected = None
    if "--figs" in sys.argv:
        idx = sys.argv.index("--figs")
        if idx + 1 < len(sys.argv):
            selected = {x.strip() for x in sys.argv[idx + 1].split(",") if x.strip()}

    for fid, pl in payloads.items():
        if selected is not None and fid not in selected:
            continue
        doc = {**common_meta, **pl}
        out_p = root / "figures" / f"{fid}_source.json"
        out_p.write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[SOURCE_JSON] {out_p} ({len(pl['panels'])} panels, pdf={pl['outputs']['pdf']['width_in']}x{pl['outputs']['pdf']['height_in']} in, pages={pl['outputs']['pdf']['pages']})")


if __name__ == "__main__":
    main()
