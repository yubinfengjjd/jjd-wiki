#!/usr/bin/env python3
"""
Refresh ONLY figures/sfig11_source.json after final 5-point precision fix on sfig11.
Does NOT touch any of the other 20 locked figures or their source.json files.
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


def file_meta(root: Path, rel: str) -> dict:
    p = root / rel
    if not p.exists():
        raise FileNotFoundError(f"Missing required provenance file: {p}")
    return {
        "path": rel.replace("\\", "/"),
        "sha256": hashlib.sha256(p.read_bytes()).hexdigest(),
        "size_bytes": p.stat().st_size,
    }


def pdf_meta(root: Path, rel: str) -> dict:
    m = file_meta(root, rel)
    doc = pymupdf.open(str(root / rel))
    pg = doc[0]
    fonts = sorted({f[3] for f in pg.get_fonts(full=True) if f[3]})
    m["pages"] = len(doc)
    m["width_in"] = round(float(pg.rect.width) / 72.0, 4)
    m["height_in"] = round(float(pg.rect.height) / 72.0, 4)
    m["embedded_fonts"] = fonts
    doc.close()
    return m


def main() -> None:
    root = resolve_root()
    now_utc = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    panel_defs = {
        "A": (["data_small/pb_tnk_thin.rds"], "replicated_full"),
        "B": (["data_small/pb_tnk_thin.rds"], "replicated_full"),
        "C": (["data_small/pb_tnk_thin.rds"], "replicated_frozen_16markers"),
        "D": (["data_small/pb_tnk_thin.rds"], "replicated_cd8a_cd4_ncam1"),
        "E": (["data_small/pb_tnk_thin.rds"], "replicated_full"),
        "F": (["data_small/roe_tables.rds"], "replicated_full_explicit_as_pbnk9_cap_9.99"),
        "G": (["data_small/pb_tnk_thin.rds"], "replicated_full_coord_fixed_1to1_with_H"),
        "H": (["data_small/pb_tnk_thin.rds"], "replicated_full_real_ncam1_fcgr3a_coord_fixed_1to1_with_G"),
        "I": (["data_small/pb_tnk_thin.rds"], "replicated_full_real_ncam1_fcgr3a"),
        "J": (["data_small/pb_tnk_thin.rds"], "replicated_5_frozen_cytotoxic_genes"),
        "L": (["data_small/roe_tables.rds"], "replicated_full_global_8x10_chisq_p"),
        "M": (["data_small/pb_mye_thin.rds", "data_small/pb_tnk_thin.rds"], "replicated_full"),
        "N": (["data_small/pb_mye_thin.rds", "data_small/pb_tnk_thin.rds"], "replicated_full"),
        "O": (["data_small/s14_spottedpy_native_distances_raw.tsv", "data_small/s14_spottedpy_distances.tsv"], "replicated_full_psa_2slides_narrow_portrait_unfiltered"),
    }

    panels_obj = {}
    for pid, (inps, status) in panel_defs.items():
        panels_obj[pid] = {
            "script": file_meta(root, f"src/panels/sfig11/sfig11_{pid}.R"),
            "panel_pdf": file_meta(root, f"runs/panels/sfig11/sfig11_{pid}.pdf"),
            "inputs": [file_meta(root, r) for r in inps],
            "status": status,
        }

    obj = {
        "paper_id": "2026-wang-arthritis-cnbp",
        "pmid_or_pmc": "PMC13169754",
        "journal": "Journal of Translational Medicine (2026) 24:673",
        "wave": "wave4b_sfig11_fix",
        "generated_utc": now_utc,
        "panel_data_contract": file_meta(root, "01_analysis/panel_data_contract.yaml"),
        "panel_spec_wave4b_sfig11_fix": file_meta(root, "src/figures/panel_spec_wave4b_sfig11_fix.yaml"),
        "wave4_crop_manifest": file_meta(root, "review/orig_panels/wave4_crop_manifest.json"),
        "cohort_scope_freeze": "e1286 frozen 12-cohort discovery atlas + GSE243917/GSE134420/GSE211584 scRNA + GSE82107/GSE55235/GSE225731/GSE46750 bulk + GSE228972 PsA Visium (E-MTAB-8322 & SDY2213 excluded per Gate 1 Option B)",
        "scale_factor": 1.0,
        "strict_zero_new_stats": True,
        "canvas_purity_iron_law_7a": "Zero uninvited grey QA disclaimers on figure canvas; all caveats/gaps documented in companion_notes and this source.json.",
        "figure_id": "sfig11",
        "original_figure": "Supplementary Fig. 11 (S11A-S11J, S11L-S11O computable; S11K thin_object_omitted per panel_data_contract.yaml)",
        "compositor": file_meta(root, "src/figures/compose_sfig11.py"),
        "companion_notes": file_meta(root, "runs/sfig11_notes.md"),
        "outputs": {
            "pdf": pdf_meta(root, "figures/sfig11.pdf"),
            "png": file_meta(root, "figures/sfig11.png"),
            "side_by_side": file_meta(root, "review/sfig11_side_by_side.png"),
            "contact_sheet": file_meta(root, "review/panels/sfig11_contact_sheet.png"),
        },
        "excluded_slots": {
            "K": {
                "status": "thin_object_omitted",
                "reason": "Frozen data_small/pb_tnk_thin.rds$expr_key is 51 x 233,323 with 0 rows for KIR/KLRC/NCR NK receptor family; omitted honestly without grey placeholder or fabrication (aligned with 01_analysis/panel_data_contract.yaml and runs/sfig11_notes.md).",
            },
            "SDY2213_RA_4_slides": {
                "status": "excluded_gated_access",
                "reason": "ImmPort SDY2213 4 RA Visium slides excluded per Gate 1 Option B (S11O replicates GSE228972 GSM7146857 & GSM7146858).",
            },
        },
        "s11_fix_disclosures": {
            "F_cap_explicit": "AS/PBNK_9 true R(o/e) = 9.99456 capped visually at x = 4.50 with explicit crimson-outlined triangle (shape=24), right arrow, and bold 9.99 readout.",
            "GH_same_projection_parity": "S11G and S11H locked to identical coord_fixed(ratio=1), xlim=[-4.8,5.0], ylim=[-14.8,4.4], external right legends, and exact 1:1 raster width/height.",
            "L_global_chisq_scope": "On-plot label explicitly reads Global 8x10 chi2 P < 2.2e-16 from frozen roe_tables.rds$PB_TNK$chisq_p (full 8 diseases x 10 PB T/NK subclusters contingency table; zero inline stat calls).",
            "O_narrow_portrait_unfiltered": "S11O narrowed to 6.60 x 2.68 in (per-slice effective boxplot frame w/h = 0.8184) using coord_cartesian over 100% unfiltered observations (GSM7146857 n=383/439, wilcox_p=7.17e-129; GSM7146858 n=234/294, wilcox_p=1.20e-91).",
            "K_contract_aligned": "01_analysis/panel_data_contract.yaml updated to internal_computable=S11A-S11J, S11L-S11O and thin_object_omitted=S11K.",
        },
        "panels": panels_obj,
    }

    out = root / "figures" / "sfig11_source.json"
    out.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[SOURCE_JSON] {out} (sfig11.pdf sha256={obj['outputs']['pdf']['sha256']})")


if __name__ == "__main__":
    main()
