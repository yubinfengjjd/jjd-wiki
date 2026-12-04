#!/usr/bin/env python3
"""
Refresh ONLY figures/sfig10_source.json and figures/sfig12_source.json for Wave 4B final 2-figure fix.
Strictly isolated from sfig11_source.json, panel_spec_wave4b.yaml, and panel_data_contract.yaml.
Zero hardcoded local paths.
"""
from __future__ import annotations

import hashlib
import json
import os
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
        "wave": "wave4b_fix",
        "generated_utc": now_iso,
        "panel_data_contract": ref("01_analysis/panel_data_contract.yaml"),
        "panel_spec_wave4b_fix": ref("src/figures/panel_spec_wave4b_fix.yaml"),
        "wave4_crop_manifest": ref("review/orig_panels/wave4_crop_manifest.json"),
        "cohort_scope_freeze": "e1286 frozen 12-cohort discovery atlas + GSE243917/GSE134420 (18x15,483 expr_key, 97,353 nonzeros)/GSE211584 scRNA + GSE82107/GSE55235/GSE225731/GSE46750 bulk (E-MTAB-8322 excluded per Owner e1286)",
        "scale_factor": 1.000000,
        "strict_zero_new_stats": True,
        "canvas_purity_iron_law_7a": "Zero uninvited grey QA disclaimers on figure canvas; all caveats/gaps documented in companion_notes and this source.json.",
    }

    payloads = {
        "sfig10": {
            "figure_id": "sfig10",
            "original_figure": "Supplementary Fig. 10 (E-N all 10 computable panels; A-D E-MTAB-8322 excluded per e1286)",
            "compositor": ref("src/figures/compose_sfig10.py"),
            "companion_notes": ref("runs/sfig10_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/sfig10.pdf"), **pdf_meta(root / "figures" / "sfig10.pdf")},
                "png": ref("figures/sfig10.png"),
                "side_by_side": ref("review/sfig10_side_by_side.png"),
                "contact_sheet": ref("review/panels/sfig10_contact_sheet.png"),
            },
            "excluded_slots": {
                "A-D": {
                    "status": "excluded_external_unavailable",
                    "reason": "E-MTAB-8322 excluded per Owner e1286 (01_analysis/panel_data_contract.yaml).",
                }
            },
            "panels": {
                "E": {"script": ref("src/panels/sfig10/sfig10_E.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_E.pdf"), "inputs": [ref("data_small/val_gse243917_thin.tsv.gz")], "status": "replicated_full"},
                "F": {"script": ref("src/panels/sfig10/sfig10_F.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_F.pdf"), "inputs": [ref("data_small/val_gse243917_thin.tsv.gz")], "status": "replicated_frozen_8markers"},
                "G": {"script": ref("src/panels/sfig10/sfig10_G.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_G.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_full"},
                "H": {
                    "script": ref("src/panels/sfig10/sfig10_H.R"),
                    "panel_pdf": ref("runs/panels/sfig10/sfig10_H.pdf"),
                    "inputs": [ref("data_small/val_sc_thin.rds"), ref("data_small/val_sc_summary.tsv")],
                    "columns_or_pathways": ["GSE134420 expr_key (18x15,483, 97,353 nonzeros): Cnbp, Cd68, Cd14, Myc, Eno1, Pkm, Ldha, Ldhb module across SIA_5/SIA_2/SIA_1/SIA_0"],
                    "statistical_method": "L1 native gghalves::geom_half_violin + inner boxplot (descriptive, 0 inline stat tests).",
                    "status": "replicated_full_18gene_expr_key_descriptive",
                },
                "I": {
                    "script": ref("src/panels/sfig10/sfig10_I.R"),
                    "panel_pdf": ref("runs/panels/sfig10/sfig10_I.pdf"),
                    "inputs": [ref("data_small/val_sc_thin.rds")],
                    "columns_or_pathways": ["GSE134420 all 15 frozen seurat_clusters (0..14) x all 18 retained mouse markers in expr_key (Cnbp, Cd68, Cd14, Lyz2, S100a8, S100a9, Itgam, Cd163, Cd86, Myc, Eno1, Pkm, Ldha, Ldhb, Anxa1, Fpr2, Cd3d, Nkg7)"],
                    "statistical_method": "L1 native marker bubble dotplot in JTM SFig10I terracotta ramp (0 inline stat tests).",
                    "status": "replicated_frozen_18markers",
                },
                "J": {
                    "script": ref("src/panels/sfig10/sfig10_J.R"),
                    "panel_pdf": ref("runs/panels/sfig10/sfig10_J.pdf"),
                    "inputs": [ref("data_small/val_sc_thin.rds")],
                    "columns_or_pathways": ["GSE134420 all 15 seurat_clusters (0..14) Cnbp+ inflammatory/glycolytic module (mean of Cnbp, Cd14, S100a8, Itgam, Cd86, Eno1, Pkm, Ldha, Anxa1 from 18x15,483 expr_key)"],
                    "statistical_method": "L1 native vertical violins + inner white boxplots + dashed median trendline (descriptive, 0 inline stat tests).",
                    "status": "replicated_18gene_expr_key_module_descriptive",
                },
                "K": {"script": ref("src/panels/sfig10/sfig10_K.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_K.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_full"},
                "L": {"script": ref("src/panels/sfig10/sfig10_L.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_L.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_marker_supported_lineages"},
                "M": {"script": ref("src/panels/sfig10/sfig10_M.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_M.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_descriptive_zero_inline_stats"},
                "N": {"script": ref("src/panels/sfig10/sfig10_N.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_N.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_frozen_18markers"},
            },
        },
        "sfig12": {
            "figure_id": "sfig12",
            "original_figure": "Supplementary Fig. 12 (A-K all 11 panels; S12K narrowed to portrait aspect matching Original SFig12K)",
            "compositor": ref("src/figures/compose_sfig12.py"),
            "companion_notes": ref("runs/sfig12_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/sfig12.pdf"), **pdf_meta(root / "figures" / "sfig12.pdf")},
                "png": ref("figures/sfig12.png"),
                "side_by_side": ref("review/sfig12_side_by_side.png"),
                "contact_sheet": ref("review/panels/sfig12_contact_sheet.png"),
            },
            "excluded_slots": {},
            "panels": {
                "A": {"script": ref("src/panels/sfig12/sfig12_A.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_A.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz")], "status": "replicated_full"},
                "B": {"script": ref("src/panels/sfig12/sfig12_B.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_B.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz")], "status": "replicated_cd3e_ncam1_cd4"},
                "C": {"script": ref("src/panels/sfig12/sfig12_C.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_C.pdf"), "inputs": [ref("data_small/s_wave2to4_subcluster_markers_summary.tsv")], "status": "replicated_frozen_9markers"},
                "D": {"script": ref("src/panels/sfig12/sfig12_D.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_D.pdf"), "inputs": [ref("data_small/roe_tables.rds")], "status": "replicated_full"},
                "E": {"script": ref("src/panels/sfig12/sfig12_E.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_E.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz")], "status": "replicated_full"},
                "F": {"script": ref("src/panels/sfig12/sfig12_F.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_F.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz")], "status": "replicated_honest_proxy_strata_zero_cd16_claim"},
                "G": {"script": ref("src/panels/sfig12/sfig12_G.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_G.pdf"), "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")], "status": "replicated_full"},
                "H": {"script": ref("src/panels/sfig12/sfig12_H.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_H.pdf"), "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")], "status": "replicated_full"},
                "I": {"script": ref("src/panels/sfig12/sfig12_I.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_I.pdf"), "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_spearman.tsv"), ref("src/figures/jtm_primitives.R")], "status": "replicated_full_jtm_primitives"},
                "J": {"script": ref("src/panels/sfig12/sfig12_J.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_J.pdf"), "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_spearman.tsv"), ref("src/figures/jtm_primitives.R")], "status": "replicated_full_jtm_primitives"},
                "K": {"script": ref("src/panels/sfig12/sfig12_K.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_K.pdf"), "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")], "status": "replicated_full_portrait_aspect_matched"},
            },
        },
    }

    for fid, pl in payloads.items():
        doc = {**common_meta, **pl}
        out_p = root / "figures" / f"{fid}_source.json"
        out_p.write_text(json.dumps(doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[SOURCE_JSON] {out_p} ({len(pl['panels'])} panels, pdf={pl['outputs']['pdf']['width_in']}x{pl['outputs']['pdf']['height_in']} in, pages={pl['outputs']['pdf']['pages']})")


if __name__ == "__main__":
    main()
