#!/usr/bin/env python3
"""
Generate machine-verifiable figures/fig05_source.json .. fig08_source.json for Wave 2 (fig05-fig08, 40 computational panels + 1 excluded 8B).
Computes live SHA-256 digests and size_bytes of every frozen input, panel script, rendered PDF/PNG, and companion notes file.
Zero hardcoded local paths: resolves PAPER_ROOT via environment or relative script location.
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
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return {
        "sha256": h.hexdigest(),
        "size_bytes": path.stat().st_size,
    }


def file_ref(root: Path, rel_path: str) -> dict:
    p = root / rel_path
    if not p.exists():
        raise FileNotFoundError(f"Missing provenance file: {p}")
    info = sha256_file(p)
    return {"path": rel_path.replace("\\", "/"), **info}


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

    fig05_c_edges_path = root / "runs" / "panels" / "fig05" / "fig05_C_edges.json"
    fig05_c_edges = json.loads(fig05_c_edges_path.read_text(encoding="utf-8"))

    _hash_cache: dict[str, dict] = {}

    def ref(rel: str) -> dict:
        k = rel.replace("\\", "/")
        if k not in _hash_cache:
            _hash_cache[k] = file_ref(root, k)
        return _hash_cache[k]

    common_meta = {
        "paper_id": "2026-wang-arthritis-cnbp",
        "pmid_or_pmc": "PMC13169754",
        "journal": "Journal of Translational Medicine (2026) 24:673",
        "generated_utc": now_iso,
        "panel_data_contract": ref("01_analysis/panel_data_contract.yaml"),
        "cohort_scope_freeze": "e1286 frozen 12-cohort discovery atlas (80 samples, 615,986 cells) + Wave 2 external bulk/scRNA & Visium spatial validation cohorts (SRP330356, GSE194315, E-MTAB-11791, E-MTAB-8322, E-MTAB-11611, E-MTAB-6141, and SDY2213 excluded per Gate 1 Option B / e1286)",
        "scale_factor": 1.000000,
        "canvas_purity_iron_law_7a": "Zero uninvited grey QA disclaimers on figure canvas; all caveats/gaps documented in companion_notes and this source.json.",
    }

    figures_payload = {
        "fig05": {
            "figure_id": "fig05",
            "original_figure": "Fig. 5 (A-F)",
            "compositor": ref("src/figures/compose_fig05.py"),
            "companion_notes": ref("runs/fig05_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/fig05.pdf"), **pdf_meta(root / "figures" / "fig05.pdf")},
                "png": ref("figures/fig05.png"),
                "side_by_side": ref("review/fig05_side_by_side.png"),
                "contact_sheet": ref("review/panels/fig05_contact_sheet.png"),
            },
            "excluded_slots": {
                "SDY2213_RA_4_slides": {
                    "status": "excluded_gated_access",
                    "reason": "RA3A/RA3B/RA6A/RA6B (ImmPort SDY2213) excluded per Gate 1 Option B; panel 5F replicates both public GSE228972 PsA slides (GSM7146857, GSM7146858).",
                }
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/fig05/fig05_A.R"),
                    "panel_pdf": ref("runs/panels/fig05/fig05_A.pdf"),
                    "inputs": [ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")],
                    "columns_or_pathways": ["UMAP_1, UMAP_2, REACTOME_PYRUVATE (n=42,634 synovial myeloid cells)"],
                    "statistical_method": "Synovium myeloid UMAP colored by REACTOME_PYRUVATE_METABOLISM AUCell score.",
                    "status": "replicated_full",
                },
                "B": {
                    "script": ref("src/panels/fig05/fig05_B.R"),
                    "panel_pdf": ref("runs/panels/fig05/fig05_B.pdf"),
                    "inputs": [ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")],
                    "columns_or_pathways": ["subcluster (SynMye_0..7), GOBP_LACTATE"],
                    "statistical_method": "L1 native gghalves::geom_half_violin + inner white boxplot (outlier.shape=NA) + Kruskal-Wallis test (P < 2.2e-16).",
                    "status": "replicated_full",
                },
                "C": {
                    "script": ref("src/panels/fig05/fig05_C.R"),
                    "panel_pdf": ref("runs/panels/fig05/fig05_C.pdf"),
                    "inputs": [
                        ref("data_small/s9_tf_extended_viper.tsv"),
                        ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz"),
                        ref("runs/panels/fig05/fig05_C_edges.json"),
                    ],
                    "columns_or_pathways": ["DoRothEA A-E MYC (7 glycolytic/pyruvate/lactate targets) & ZNF513 (2 direct targets: AKR1A1, ENO1)"],
                    "statistical_method": "100% programmatic direct TF->target igraph/ggraph directed network (ZERO shared hub fan-out and ZERO hand-coded edges).",
                    "programmatic_edges": fig05_c_edges,
                    "status": "replicated_full_programmatic_myc_znf513",
                },
                "D": {
                    "script": ref("src/panels/fig05/fig05_D.R"),
                    "panel_pdf": ref("runs/panels/fig05/fig05_D.pdf"),
                    "inputs": [
                        ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz"),
                        ref("data_small/s9_tf_extended_syn_mye_cells.tsv.gz"),
                    ],
                    "columns_or_pathways": ["HALLMARK_GLYCOLYSIS, REACTOME_PYRUVATE, GOBP_LACTATE vs ZNF513 & MYC DoRothEA A-E VIPER NES"],
                    "statistical_method": "2x3 scatter + linear trend + top/right marginal densities; true signed Spearman R & P computed across ALL 42,634 cells (ZERO zero-clamping).",
                    "status": "replicated_full",
                },
                "E": {
                    "script": ref("src/panels/fig05/fig05_E.R"),
                    "panel_pdf": ref("runs/panels/fig05/fig05_E.pdf"),
                    "inputs": [
                        ref("data_small/s10_monocle3_pseudotime.tsv"),
                        ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz"),
                    ],
                    "columns_or_pathways": ["Monocle3 pseudotime, ENO1 expression, SynMye_0..7"],
                    "statistical_method": "Top ENO1 smoothed pseudotime trajectory curves aligned above native ggridges::geom_density_ridges subcluster pseudotime distributions.",
                    "status": "replicated_full",
                },
                "F": {
                    "script": ref("src/panels/fig05/fig05_F.R"),
                    "panel_pdf": ref("runs/panels/fig05/fig05_F.pdf"),
                    "inputs": [
                        ref("data_small/s13_visium_spots_spatial_ssgsea.tsv.gz"),
                        ref("runs/visium_orientation_check.json"),
                    ],
                    "columns_or_pathways": ["GSM7146857 & GSM7146858: c2l_CNBP_pos_Mac, expr_MYC, expr_ENO1, ssgsea_HALLMARK_GLYCOLYSIS, ssgsea_REACTOME_PYRUVATE (verified horizontal orientation x=-spatial_y, y=-spatial_x)"],
                    "statistical_method": "Side-by-side green-header PsA Visium cards in verified horizontal orientation with spatial Cell2location, MYC/ENO1 horizontal boxplots (two-sided Wilcoxon), glycolysis/pyruvate spatial maps, and dual gghalves mirrored rainclouds.",
                    "status": "replicated_full_psa_2slides",
                },
            },
        },
        "fig06": {
            "figure_id": "fig06",
            "original_figure": "Fig. 6 (A-R)",
            "compositor": ref("src/figures/compose_fig06.py"),
            "companion_notes": ref("runs/fig06_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/fig06.pdf"), **pdf_meta(root / "figures" / "fig06.pdf")},
                "png": ref("figures/fig06.png"),
                "side_by_side": ref("review/fig06_side_by_side.png"),
                "contact_sheet": ref("review/panels/fig06_contact_sheet.png"),
            },
            "excluded_slots": {
                "D": {
                    "status": "external_unavailable_verified",
                    "reason": "Public GEO GSE277596 metadata omits clinical treatment-response labels (73 unique PIDs audited for diagnosis in runs/s12_wave2_closure_receipt.json; zero endpoint substitution).",
                },
                "G": {
                    "status": "excluded_fastq_only",
                    "reason": "E-MTAB-11611 RAW FASTQ-only cohort excluded per Gate 1 Option B.",
                },
                "H": {
                    "status": "excluded_fastq_only",
                    "reason": "E-MTAB-6141 RAW FASTQ-only cohort excluded per Gate 1 Option B.",
                },
                "I": {
                    "status": "excluded_partial_replication_approved",
                    "reason": "E-MTAB-8322 frozen excluded_partial_replication_approved per Owner e1286.",
                },
                "J": {
                    "status": "excluded_partial_replication_approved",
                    "reason": "E-MTAB-8322 frozen excluded_partial_replication_approved per Owner e1286.",
                },
                "K": {
                    "status": "excluded_partial_replication_approved",
                    "reason": "E-MTAB-8322 frozen excluded_partial_replication_approved per Owner e1286.",
                },
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/fig06/fig06_A.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_A.pdf"),
                    "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")],
                    "columns_or_pathways": ["GSE89408 (n=202): Syn_CNBP_mac ssGSEA across Healthy/OA/RA"],
                    "statistical_method": "Boxplot + jitter with exact two-sided Wilcoxon P brackets from s12_group_wilcox.tsv.",
                    "status": "replicated_full",
                },
                "B": {
                    "script": ref("src/panels/fig06/fig06_B.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_B.pdf"),
                    "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")],
                    "columns_or_pathways": ["GSE55235 (n=30): Syn_CNBP_mac ssGSEA across Healthy/OA/RA"],
                    "statistical_method": "Boxplot + jitter with exact two-sided Wilcoxon P brackets from s12_group_wilcox.tsv.",
                    "status": "replicated_full",
                },
                "C": {
                    "script": ref("src/panels/fig06/fig06_C.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_C.pdf"),
                    "inputs": [
                        ref("src/figures/jtm_primitives.R"),
                        ref("data_small/s12_bulk_scores.tsv"),
                        ref("data_small/s12_spearman.tsv"),
                        ref("data_small/s12_lm_forest.tsv"),
                    ],
                    "columns_or_pathways": ["GSE225731 (n=74): Syn_CNBP_mac vs TJC28, SJC28, VASM, DAS28CRP"],
                    "statistical_method": "4-facet Spearman correlation + lm CI strip via jtm_primitives.R::plot_jtm_corr_scatter() with exact frozen R, P, BH FDR (age+sex HC3 robust sensitivity logged in runs/fig06_notes.md).",
                    "status": "replicated_full",
                },
                "E": {
                    "script": ref("src/panels/fig06/fig06_E.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_E.pdf"),
                    "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")],
                    "columns_or_pathways": ["GSE46750 (n=24): Syn_CNBP_mac Normal/reactive vs Inflammatory"],
                    "statistical_method": "L1 native gghalves::geom_half_violin + inner boxplot + exact two-sided Wilcoxon P = 0.008.",
                    "status": "replicated_full",
                },
                "F": {
                    "script": ref("src/panels/fig06/fig06_F.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_F.pdf"),
                    "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")],
                    "columns_or_pathways": ["GSE82107 (n=17): Syn_CNBP_mac Healthy vs OA"],
                    "statistical_method": "L1 native gghalves::geom_half_violin + inner boxplot + exact two-sided Wilcoxon P = 0.019.",
                    "status": "replicated_full",
                },
                "L": {
                    "script": ref("src/panels/fig06/fig06_L.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_L.pdf"),
                    "inputs": [ref("data_small/val_gse243917_thin.tsv.gz")],
                    "columns_or_pathways": ["GSE243917 (n=21,956 RA myeloid cells): UMAP_1, UMAP_2, ct_subtype (M-0..M-14)"],
                    "statistical_method": "External RA myeloid UMAP with centroid subtype indices (tidydr + ggrastr).",
                    "status": "replicated_full",
                },
                "M": {
                    "script": ref("src/panels/fig06/fig06_M.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_M.pdf"),
                    "inputs": [ref("data_small/val_gse243917_thin.tsv.gz")],
                    "columns_or_pathways": ["GSE243917 (11 RA donors): top-7 myeloid subtype proportions"],
                    "statistical_method": "Donor-level subtype proportion boxplots + top summary composition donut (RA donors only; no OA group fabricated).",
                    "status": "replicated_ra_only_public_scope",
                },
                "N": {
                    "script": ref("src/panels/fig06/fig06_N.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_N.pdf"),
                    "inputs": [ref("data_small/val_gse243917_thin.tsv.gz")],
                    "columns_or_pathways": ["GSE243917: 4-gene mean expression proxy (MYC/ANXA1/CD86/LYZ) across top-7 RA myeloid subtypes (original full CNBP+ macrophage AUCell signature absent from frozen thin table)"],
                    "statistical_method": "L1 native ggridges::geom_density_ridges + Kruskal-Wallis test (P < 2.2e-16) on 4-gene proxy endpoint, disclosed honestly vs original CNBP+ macrophage signature.",
                    "status": "partial_replication_proxy_endpoint",
                },
                "O": {
                    "script": ref("src/panels/fig06/fig06_O.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_O.pdf"),
                    "inputs": [ref("data_small/val_gse243917_thin.tsv.gz")],
                    "columns_or_pathways": ["GSE243917: 4-gene mean expression proxy (CD14/CD163/S100A8/S100A9) across top-7 RA myeloid subtypes (original T-cell differentiation AUCell score absent from frozen thin table)"],
                    "statistical_method": "L1 native ggridges::geom_density_ridges_gradient + Kruskal-Wallis test (P < 2.2e-16) on 4-gene proxy endpoint, disclosed honestly vs original T-cell differentiation score.",
                    "status": "partial_replication_proxy_endpoint",
                },
                "P": {
                    "script": ref("src/panels/fig06/fig06_P.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_P.pdf"),
                    "inputs": [ref("data_small/val_sc_thin.rds")],
                    "columns_or_pathways": ["GSE134420 (n=15,483 mouse SIA myeloid cells): UMAP_1, UMAP_2, cluster 0..9"],
                    "statistical_method": "Mouse SIA myeloid UMAP with centroid indices (tidydr + ggrastr).",
                    "status": "replicated_full",
                },
                "Q": {
                    "script": ref("src/panels/fig06/fig06_Q.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_Q.pdf"),
                    "inputs": [ref("data_small/val_sc_thin.rds")],
                    "columns_or_pathways": ["GSE134420: subcluster proportions across SIA_0, SIA_1, SIA_2, SIA_5"],
                    "statistical_method": "Alluvial proportion bar + ribbon flow across SIA timepoints.",
                    "status": "replicated_full",
                },
                "R": {
                    "script": ref("src/panels/fig06/fig06_R.R"),
                    "panel_pdf": ref("runs/panels/fig06/fig06_R.pdf"),
                    "inputs": [ref("data_small/val_sc_thin.rds")],
                    "columns_or_pathways": ["GSE134420: Cnbp single-gene expression proxy & Myc/Eno1/Pkm/Ldha/Ldhb 5-gene glycolytic proxy across clusters 0..9 (original mouse CNBP+ Mac & T-cell differentiation AUCell signatures absent from frozen val_sc_thin.rds)"],
                    "statistical_method": "Stacked gghalves half-violin (Cnbp single-gene proxy) + jitter/boxplot (5-gene glycolytic proxy) + Kruskal-Wallis tests (both P < 2.2e-16).",
                    "status": "partial_replication_proxy_endpoint",
                },
            },
        },
        "fig07": {
            "figure_id": "fig07",
            "original_figure": "Fig. 7 (A-O)",
            "compositor": ref("src/figures/compose_fig07.py"),
            "companion_notes": ref("runs/fig07_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/fig07.pdf"), **pdf_meta(root / "figures" / "fig07.pdf")},
                "png": ref("figures/fig07.png"),
                "side_by_side": ref("review/fig07_side_by_side.png"),
                "contact_sheet": ref("review/panels/fig07_contact_sheet.png"),
            },
            "excluded_slots": {},
            "non_fabrication_audit": {
                "cellchat_anxa1_fpr3_rows": 0,
                "cellchat_cd86_cd28_rows": 0,
                "cellchat_total_input_rows": 2438,
                "cellchat_plotted_p_lt_001_rows": 2416,
                "cellchat_tnk_to_cnbp_mac_sig_edges": 72,
                "cellchat_tnk_to_cnbp_mac_unique_lr": 26,
                "absent_8cohort_intersection_genes": ["FCGR3A", "FPR3", "CD86", "CD8A", "NKG7", "GNLY"],
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/fig07/fig07_A.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_A.pdf"),
                    "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz"), ref("data_small/s11_tnk_lineage_verification.tsv")],
                    "columns_or_pathways": ["Synovium T/NK UMAP (n=49,259 cells, 7 subclusters SynTNK_0..6 incl. RGS10+ T & CD56+CD16- NK)"],
                    "statistical_method": "Harmony UMAP colored by 7 verified synovial T/NK subclusters (tidydr + ggrastr).",
                    "status": "replicated_full",
                },
                "B": {
                    "script": ref("src/panels/fig07/fig07_B.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_B.pdf"),
                    "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz")],
                    "columns_or_pathways": ["disease (AS, OA, PsA, RA; IA absent per e1286), subcluster (SynTNK_0..6)"],
                    "statistical_method": "Stacked alluvial proportion flow across 4 frozen synovial arthritis types.",
                    "status": "replicated_full_frozen_scope",
                },
                "C": {
                    "script": ref("src/panels/fig07/fig07_C.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_C.pdf"),
                    "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz")],
                    "columns_or_pathways": ["UMAP_1, UMAP_2, disease (AS, OA, PsA, RA)"],
                    "statistical_method": "2x4 uniform-square grid (Iron Law 8A coord_fixed ratio=1): top colored UMAPs + bottom black-canvas magma 2D KDE tiles with dashed contours.",
                    "status": "replicated_full_frozen_scope",
                },
                "D": {
                    "script": ref("src/panels/fig07/fig07_D.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_D.pdf"),
                    "inputs": [ref("data_small/s11_cellchat_lr_summary.tsv")],
                    "columns_or_pathways": ["All 15 synovial clusters, 2,416 plotted rows (pval < 0.01) filtered from 2,438 frozen input rows across 25 CellChat v2 pathways (CD86=0 sig edges)"],
                    "statistical_method": "Honest incoming vs outgoing signaling strength across all 25 significant CellChat v2 pathways (2,416 pval < 0.01 rows from 2,438 input rows; ZERO fabricated CD86 signaling).",
                    "status": "partial_honest_all25_pathways_cd86_absent",
                },
                "E": {
                    "script": ref("src/panels/fig07/fig07_E.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_E.pdf"),
                    "inputs": [
                        ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz"),
                        ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz"),
                    ],
                    "columns_or_pathways": ["Top: ANXA1 in SynMye_0..7; Bottom: CD28 in SynTNK_0..6 (CD86 absent from 11,530-gene 8-cohort intersection)"],
                    "statistical_method": "Stacked subcluster violin distributions with transparent disclosure of CD86 absence in runs/fig07_notes.md.",
                    "status": "partial_anxa1_cd28_cd86_absent_intersection",
                },
                "F": {
                    "script": ref("src/panels/fig07/fig07_F.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_F.pdf"),
                    "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz")],
                    "columns_or_pathways": ["RGS10 & IL7R across SynTNK_0..6 (IFN AUCell absent for TNK in frozen aucell_scores_thin.rds)"],
                    "statistical_method": "Stacked violin + inner boxplot + Kruskal-Wallis test (P < 2.2e-16).",
                    "status": "partial_rgs10_il7r_ifn_aucell_absent_tnk",
                },
                "G": {
                    "script": ref("src/panels/fig07/fig07_G.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_G.pdf"),
                    "inputs": [ref("data_small/roe_tables.rds")],
                    "columns_or_pathways": ["roe_tables.rds$Synovium_TNK (SynTNK_4 across RA, PsA, OA, AS)"],
                    "statistical_method": "Log2(R o/e) lollipop with exact 2x2 chisq.test(correct=FALSE) P values.",
                    "status": "replicated_full_frozen_scope",
                },
                "H": {
                    "script": ref("src/panels/fig07/fig07_H.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_H.pdf"),
                    "inputs": [ref("data_small/s_wave2to4_syn_tnk_contract.tsv.gz")],
                    "columns_or_pathways": ["SynTNK_4 (n=1,373 NK cells): NCAM1+ / XCL1+KLRD1+ / Other NK (FCGR3A absent from 8-cohort intersection)"],
                    "statistical_method": "SynTNK_4 sub-UMAP colored by available NK lineage marker states.",
                    "status": "partial_fcgr3a_absent_8cohort_intersection",
                },
                "I": {
                    "script": ref("src/panels/fig07/fig07_I.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_I.pdf"),
                    "inputs": [ref("data_small/roe_tables.rds")],
                    "columns_or_pathways": ["roe_tables.rds$Synovium_TNK$roe (available comparators: CD56+CD16- NK SynTNK_4, RGS10+ T SynTNK_2, IL7R+ T SynTNK_0 across AS, OA, PsA, RA; additional NK subsets unavailable due to FCGR3A absence from 8-cohort intersection)"],
                    "statistical_method": "Multi-line disease R(o/e) profile across frozen synovial arthritis cohorts using available T/NK subtypes.",
                    "status": "partial_replication_available_subtypes",
                },
                "J": {
                    "script": ref("src/panels/fig07/fig07_J.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_J.pdf"),
                    "inputs": [
                        ref("data_small/s6_syn_tnk_fig7j_21genes.tsv"),
                        ref("src/figures/jtm_primitives.R"),
                    ],
                    "columns_or_pathways": ["16/21 detected NK receptor genes across all 6 functional categories (NCAM1, KIT, IL7R, KLRD1, CD160, CRTAM, HCST, CD59, SLAMF7, TNFRSF9, LILRB1, LAG3, HAVCR2, CD96, CD300A, LAIR1) x 3 internal SynTNK_4 Harmony k-means proxy subclusters (grouping=NK_km3_subcluster: NK_km3_c1 (NCAM1-hi) n=526, NK_km3_c2 (NCAM1-lo) n=485, NK_km3_c3 (IL7R-hi) n=362; no CD16+ phenotype inferred because FCGR3A/FCGR3B are absent from the 8-cohort intersection); 5 absent genes (KLRC1, FCGR3A, FCGR3B, SLAMF6, SIGLEC9) disclosed in runs/fig07_notes.md"],
                    "statistical_method": "L2 native ComplexHeatmap::Heatmap via jtm_primitives.R::plot_jtm_gene_heatmap() with explicit physical cell dimensions (8.6 x 8.8 mm) and bottom-left Scale expression colorbar over SynTNK_4 internal Harmony k-means proxy clusters (NK_km3_subcluster).",
                    "status": "partial_16_of_21_detected_nk_receptor_genes_proxy_km3",
                },
                "K": {
                    "script": ref("src/panels/fig07/fig07_K.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_K.pdf"),
                    "inputs": [ref("data_small/roe_tables.rds")],
                    "columns_or_pathways": ["roe_tables.rds$Synovium_Myeloid (SynMye_4) & $Synovium_TNK (CD56+CD16- NK SynTNK_4, RGS10+ T SynTNK_2; additional CD16+ NK subsets unavailable due to FCGR3A absence)"],
                    "statistical_method": "L1 native circlize 90-degree quarter-arc 3-track disease R(o/e) comparison unified on a single common numeric scale ylim=c(0, 5.2) across all 3 tracks (covering max observed R(o/e)=4.9617) with native circlize::circos.yaxis() true track-coordinate radial tick rulers (0, 2.5, 5).",
                    "status": "partial_replication_available_subtypes",
                },
                "L": {
                    "script": ref("src/panels/fig07/fig07_L.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_L.pdf"),
                    "inputs": [
                        ref("data_small/donor_prop_by_cluster.tsv"),
                        ref("src/figures/jtm_primitives.R"),
                    ],
                    "columns_or_pathways": ["Donor-level join of Synovium_Myeloid SynMye_4 vs available Synovium_TNK comparators CD56+CD16- NK (SynTNK_4) & RGS10+ T (SynTNK_2; separate CD56-CD16+ NK subset absent due to FCGR3A absence)"],
                    "statistical_method": "2 side-by-side donor-level scatter + lm CI plots via jtm_primitives.R::plot_jtm_corr_scatter() matching Fig 6C & Fig 7N cross-figure dot diameter.",
                    "status": "partial_replication_available_subtypes",
                },
                "M": {
                    "script": ref("src/panels/fig07/fig07_M.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_M.pdf"),
                    "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")],
                    "columns_or_pathways": ["GSE89408 (n=202): NK_CD56_prov ssGSEA across Healthy/OA/RA"],
                    "statistical_method": "Horizontal boxplot + jitter with exact two-sided Wilcoxon P brackets from s12_group_wilcox.tsv.",
                    "status": "replicated_full",
                },
                "N": {
                    "script": ref("src/panels/fig07/fig07_N.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_N.pdf"),
                    "inputs": [
                        ref("data_small/s12_bulk_scores.tsv"),
                        ref("data_small/s12_spearman.tsv"),
                        ref("src/figures/jtm_primitives.R"),
                    ],
                    "columns_or_pathways": ["GSE225731 (n=74): NK_CD56_prov vs DAS28CRP (n=66) & SJC28 (n=74)"],
                    "statistical_method": "2 side-by-side scatter + lm CI plots via jtm_primitives.R::plot_jtm_corr_scatter() reading exact frozen Spearman R & P from s12_spearman.tsv (0 inline stat tests).",
                    "status": "replicated_full",
                },
                "O": {
                    "script": ref("src/panels/fig07/fig07_O.R"),
                    "panel_pdf": ref("runs/panels/fig07/fig07_O.pdf"),
                    "inputs": [ref("data_small/s11_cellchat_lr_summary.tsv")],
                    "columns_or_pathways": ["72 real significant (pval < 0.01) T/NK -> CNBP_pos_Mac edges across 26 real L-R pairs (ANXA1-FPR3=0 & CD86-CD28=0); colorbar mapped directly to raw prob"],
                    "statistical_method": "Honest CellChat v2 raw communication-probability (prob) bubble plot with zero fabricated ANXA1-FPR3 or CD86-CD28 rows.",
                    "status": "replicated_honest_real_cellchat_zero_fabricated_lr",
                },
            },
        },
        "fig08": {
            "figure_id": "fig08",
            "original_figure": "Fig. 8 (A only; 8B clinical mIF excluded)",
            "compositor": ref("src/figures/compose_fig08.py"),
            "companion_notes": ref("runs/fig08_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/fig08.pdf"), **pdf_meta(root / "figures" / "fig08.pdf")},
                "png": ref("figures/fig08.png"),
                "side_by_side": ref("review/fig08_side_by_side.png"),
                "contact_sheet": ref("review/panels/fig08_contact_sheet.png"),
            },
            "excluded_slots": {
                "B": {
                    "status": "excluded_imaging",
                    "reason": "Clinical patient mIF microscopy with hospital patient case IDs strictly excluded per Gate 1 & PII hygiene; cropped strictly out of review/ (y <= 0.585).",
                },
                "SDY2213_RA_4_slides": {
                    "status": "excluded_gated_access",
                    "reason": "ImmPort SDY2213 4 RA Visium slides excluded per Gate 1 Option B.",
                },
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/fig08/fig08_A.R"),
                    "panel_pdf": ref("runs/panels/fig08/fig08_A.pdf"),
                    "inputs": [
                        ref("data_small/s13_visium_spots_c2l.tsv.gz"),
                        ref("data_small/st_perm_1000.rds"),
                        ref("runs/s14_perm_1000_summary.json"),
                        ref("runs/visium_orientation_check.json"),
                        ref("src/figures/jtm_primitives.R"),
                    ],
                    "columns_or_pathways": [
                        "GSM7146857 (1,389 spots: CD56_Mye5=198 / non-coloc parent Mye_NK=309 / Others=882; co-sourced obs_diff=+0.090793; p_std=0.0729, p_torus=0.200, n_valid_torus_shifts=694)",
                        "GSM7146858 (1,368 spots: CD56_Mye5=86 / non-coloc parent Mye_NK=204 / Others=1,078; co-sourced obs_diff=-0.115910; p_std=0.937, p_torus=0.791, n_valid_torus_shifts=788)",
                    ],
                    "statistical_method": "Compact 1x2 side-by-side green-header PsA Visium cards via jtm_primitives.R::plot_jtm_visium_card() in verified horizontal orientation (x=-spatial_y, y=-spatial_x; single card ~1.18:1, vertical boxplot ~0.85:1) bound directly to permutation input data_small/s13_visium_spots_c2l.tsv.gz, asserting exact author parent-set counts & diffs (+0.090793 / -0.115910) with honest non-significant 1,000x label & torus permutation P values.",
                    "status": "replicated_full_psa_2slides_honest_nonsig_perm",
                },
            },
        },
    }

    selected = None
    if "--figs" in sys.argv:
        i = sys.argv.index("--figs")
        if i + 1 < len(sys.argv):
            selected = set(sys.argv[i + 1].split(","))

    for fid, payload in figures_payload.items():
        if selected is not None and fid not in selected:
            continue
        full_doc = {**common_meta, **payload}
        out_path = root / "figures" / f"{fid}_source.json"
        out_path.write_text(json.dumps(full_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[SOURCE_JSON] {out_path} ({len(payload['panels'])} panels, pdf={payload['outputs']['pdf']['width_in']}x{payload['outputs']['pdf']['height_in']} in, pages={payload['outputs']['pdf']['pages']})")


if __name__ == "__main__":
    main()
