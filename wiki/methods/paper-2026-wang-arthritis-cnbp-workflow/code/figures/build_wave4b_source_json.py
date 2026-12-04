#!/usr/bin/env python3
"""
Generate machine-verifiable figures/sfig10_source.json, sfig11_source.json, sfig12_source.json for Wave 4B.
Computes live SHA-256 digests and size_bytes of every frozen input, panel script, rendered PDF/PNG, and companion notes file.
Zero hardcoded local paths. Isolated from Wave 4A source.json manifests.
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
        "wave": "wave4b",
        "generated_utc": now_iso,
        "panel_data_contract": ref("01_analysis/panel_data_contract.yaml"),
        "panel_spec_wave4b": ref("src/figures/panel_spec_wave4b.yaml"),
        "wave4_crop_manifest": ref("review/orig_panels/wave4_crop_manifest.json"),
        "cohort_scope_freeze": "e1286 frozen 12-cohort discovery atlas + GSE243917/GSE134420/GSE211584 scRNA + GSE82107/GSE55235/GSE225731/GSE46750 bulk + GSE228972 PsA Visium (E-MTAB-8322 & SDY2213 excluded per Gate 1 Option B)",
        "scale_factor": 1.000000,
        "strict_zero_new_stats": True,
        "canvas_purity_iron_law_7a": "Zero uninvited grey QA disclaimers on figure canvas; all caveats/gaps documented in companion_notes and this source.json.",
    }

    payloads = {
        "sfig10": {
            "figure_id": "sfig10",
            "original_figure": "Supplementary Fig. 10 (E-G, K-N computable; A-D & H-J excluded)",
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
                },
                "H-J": {
                    "status": "excluded_thin_matrix_not_retained",
                    "reason": "data_small/val_sc_thin.rds$GSE134420 retained UMAP & metadata (S10G) with 0-row expr_key matrix.",
                },
            },
            "panels": {
                "E": {"script": ref("src/panels/sfig10/sfig10_E.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_E.pdf"), "inputs": [ref("data_small/val_gse243917_thin.tsv.gz")], "status": "replicated_full"},
                "F": {"script": ref("src/panels/sfig10/sfig10_F.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_F.pdf"), "inputs": [ref("data_small/val_gse243917_thin.tsv.gz")], "status": "replicated_frozen_8markers"},
                "G": {"script": ref("src/panels/sfig10/sfig10_G.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_G.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_full"},
                "K": {"script": ref("src/panels/sfig10/sfig10_K.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_K.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_full"},
                "L": {"script": ref("src/panels/sfig10/sfig10_L.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_L.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_marker_supported_lineages"},
                "M": {"script": ref("src/panels/sfig10/sfig10_M.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_M.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_descriptive_zero_inline_stats"},
                "N": {"script": ref("src/panels/sfig10/sfig10_N.R"), "panel_pdf": ref("runs/panels/sfig10/sfig10_N.pdf"), "inputs": [ref("data_small/val_sc_thin.rds")], "status": "replicated_frozen_18markers"},
            },
        },
        "sfig11": {
            "figure_id": "sfig11",
            "original_figure": "Supplementary Fig. 11 (A-J, L-O computable; K excluded thin expr_key)",
            "compositor": ref("src/figures/compose_sfig11.py"),
            "companion_notes": ref("runs/sfig11_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/sfig11.pdf"), **pdf_meta(root / "figures" / "sfig11.pdf")},
                "png": ref("figures/sfig11.png"),
                "side_by_side": ref("review/sfig11_side_by_side.png"),
                "contact_sheet": ref("review/panels/sfig11_contact_sheet.png"),
            },
            "excluded_slots": {
                "K": {
                    "status": "excluded_thin_expr_key_not_retained",
                    "reason": "35-gene KIR/KLRC/NCR NK receptor panel absent from 51-gene frozen pb_tnk_thin.rds$expr_key.",
                },
                "SDY2213_RA_4_slides": {
                    "status": "excluded_gated_access",
                    "reason": "ImmPort SDY2213 4 RA Visium slides excluded per Gate 1 Option B (S11O replicates GSE228972 GSM7146857 & GSM7146858).",
                },
            },
            "panels": {
                "A": {"script": ref("src/panels/sfig11/sfig11_A.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_A.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_full"},
                "B": {"script": ref("src/panels/sfig11/sfig11_B.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_B.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_full"},
                "C": {"script": ref("src/panels/sfig11/sfig11_C.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_C.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_frozen_16markers"},
                "D": {"script": ref("src/panels/sfig11/sfig11_D.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_D.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_cd8a_cd4_ncam1"},
                "E": {"script": ref("src/panels/sfig11/sfig11_E.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_E.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_full"},
                "F": {"script": ref("src/panels/sfig11/sfig11_F.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_F.pdf"), "inputs": [ref("data_small/roe_tables.rds")], "status": "replicated_full"},
                "G": {"script": ref("src/panels/sfig11/sfig11_G.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_G.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_full"},
                "H": {"script": ref("src/panels/sfig11/sfig11_H.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_H.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_full_real_ncam1_fcgr3a"},
                "I": {"script": ref("src/panels/sfig11/sfig11_I.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_I.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_full_real_ncam1_fcgr3a"},
                "J": {"script": ref("src/panels/sfig11/sfig11_J.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_J.pdf"), "inputs": [ref("data_small/pb_tnk_thin.rds")], "status": "replicated_5_frozen_cytotoxic_genes"},
                "L": {"script": ref("src/panels/sfig11/sfig11_L.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_L.pdf"), "inputs": [ref("data_small/roe_tables.rds")], "status": "replicated_full_frozen_chisq_p"},
                "M": {"script": ref("src/panels/sfig11/sfig11_M.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_M.pdf"), "inputs": [ref("data_small/pb_mye_thin.rds"), ref("data_small/pb_tnk_thin.rds")], "status": "replicated_full"},
                "N": {"script": ref("src/panels/sfig11/sfig11_N.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_N.pdf"), "inputs": [ref("data_small/pb_mye_thin.rds"), ref("data_small/pb_tnk_thin.rds")], "status": "replicated_full"},
                "O": {"script": ref("src/panels/sfig11/sfig11_O.R"), "panel_pdf": ref("runs/panels/sfig11/sfig11_O.pdf"), "inputs": [ref("data_small/s14_spottedpy_native_distances_raw.tsv"), ref("data_small/s14_spottedpy_distances.tsv")], "status": "replicated_full_psa_2slides"},
            },
        },
        "sfig12": {
            "figure_id": "sfig12",
            "original_figure": "Supplementary Fig. 12 (A-K all 11 panels)",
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
                "K": {"script": ref("src/panels/sfig12/sfig12_K.R"), "panel_pdf": ref("runs/panels/sfig12/sfig12_K.pdf"), "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")], "status": "replicated_full"},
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
