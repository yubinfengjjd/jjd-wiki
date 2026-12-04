#!/usr/bin/env python3
"""
Generate machine-verifiable figures/sfig01_source.json .. sfig07_source.json for Wave 3 (sfig01-sfig07, 42 panels).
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
    _cache: dict[str, dict] = {}

    def ref(rel: str) -> dict:
        k = rel.replace("\\", "/")
        if k not in _cache:
            _cache[k] = file_ref(root, k)
        return _cache[k]

    common_meta = {
        "paper_id": "2026-wang-arthritis-cnbp",
        "pmid_or_pmc": "PMC13169754",
        "journal": "Journal of Translational Medicine (2026) 24:673",
        "generated_utc": now_iso,
        "panel_data_contract": ref("01_analysis/panel_data_contract.yaml"),
        "cohort_scope_freeze": "e1286 frozen 12-cohort discovery atlas (615,986 cells) + Wave 3 supplementary audits (SRP330356, GSE194315, E-MTAB-11791, E-MTAB-8322, SDY2213 excluded per Gate 1 Option B / e1286)",
        "scale_factor": 1.000000,
        "canvas_purity_iron_law_7a": "Zero uninvited grey QA disclaimers on figure canvas; all caveats/gaps documented in companion_notes and this source.json.",
    }

    def fig_outputs(fid: str) -> dict:
        return {
            "pdf": {**ref(f"figures/{fid}.pdf"), **pdf_meta(root / "figures" / f"{fid}.pdf")},
            "png": ref(f"figures/{fid}.png"),
            "side_by_side": ref(f"review/{fid}_side_by_side.png"),
            "contact_sheet": ref(f"review/panels/{fid}_contact_sheet.png"),
        }

    payloads = {
        "sfig01": {
            "figure_id": "sfig01",
            "paper_json_id": "sfig01-12967-2026-8075-moesm1-e",
            "original_figure": "Supplementary Fig. 1 (A-B)",
            "compositor": ref("src/figures/compose_sfig01.py"),
            "companion_notes": ref("runs/sfig01_notes.md"),
            "outputs": fig_outputs("sfig01"),
            "excluded_slots": {},
            "panels": {
                "A": {
                    "script": ref("src/panels/sfig01/sfig01_A.R"),
                    "panel_pdf": ref("runs/panels/sfig01/sfig01_A.pdf"),
                    "inputs": [ref("data_small/lisi_cells_thin.tsv"), ref("data_small/lisi_summary.tsv")],
                    "columns_or_pathways": ["12 frozen discovery cohort/compartment iLISI distributions (merge PCA vs harmony; 48,000 stage-sampled records: 24,000 PCA + 24,000 Harmony without shared cell key; unpaired P is descriptive replay)"],
                    "statistical_method": "2x6 faceted boxplots with unpaired descriptive two-sided Wilcoxon rank-sum P brackets.",
                    "status": "replicated_full_frozen_scope",
                },
                "B": {
                    "script": ref("src/panels/sfig01/sfig01_B.R"),
                    "panel_pdf": ref("runs/panels/sfig01/sfig01_B.pdf"),
                    "inputs": [ref("data_small/syn_harmony_thin.rds"), ref("data_small/lisi_cells_thin.tsv")],
                    "columns_or_pathways": ["GSE152805 (n=13,739 cells, 3 OA samples): top PCA vs Harmony iLISI normalized density (merge median 1.000 -> harmony median 2.240) + bottom post-Harmony UMAP (umap_pre is NULL in frozen thin RDS)"],
                    "statistical_method": "Honest pre/post iLISI density shift paired with post-Harmony UMAP (zero fabricated pre-Harmony coordinates).",
                    "status": "partial_replication_harmony_umap_and_lisi_density",
                },
            },
        },
        "sfig02": {
            "figure_id": "sfig02",
            "paper_json_id": "sfig02-12967-2026-8075-moesm1-e",
            "original_figure": "Supplementary Fig. 2 (A-H)",
            "compositor": ref("src/figures/compose_sfig02.py"),
            "companion_notes": ref("runs/sfig02_notes.md"),
            "outputs": fig_outputs("sfig02"),
            "excluded_slots": {},
            "panels": {
                "A": {
                    "script": ref("src/panels/sfig02/sfig02_A.R"),
                    "panel_pdf": ref("runs/panels/sfig02/sfig02_A.pdf"),
                    "inputs": [ref("data_small/pb_harmony_thin.rds")],
                    "columns_or_pathways": ["PB Harmony UMAP (334,914 cells) by frozen PB diseases (IA absent per e1286)"],
                    "statistical_method": "Harmony UMAP colored by PB disease group.",
                    "status": "replicated_full_frozen_scope",
                },
                "B": {
                    "script": ref("src/panels/sfig02/sfig02_B.R"),
                    "panel_pdf": ref("runs/panels/sfig02/sfig02_B.pdf"),
                    "inputs": [ref("data_small/pb_harmony_thin.rds")],
                    "columns_or_pathways": ["PB UMAP feature plots: CD3D, CD27, CD79A, CD14"],
                    "statistical_method": "2x2 uniform-square feature UMAPs.",
                    "status": "replicated_full",
                },
                "C": {
                    "script": ref("src/panels/sfig02/sfig02_C.R"),
                    "panel_pdf": ref("runs/panels/sfig02/sfig02_C.pdf"),
                    "inputs": [ref("data_small/s6_major_cluster_volcano.tsv.gz"), ref("data_small/pb_harmony_thin.rds")],
                    "columns_or_pathways": ["PB 41 fine subclusters mapped to T/NK, Myeloid, B, Other (32,800 sampled bg rows + top200_up/down)"],
                    "statistical_method": "Max positive subcluster avg_log2FC per gene per major lineage (y-axis honestly labeled Max subcluster Log2 FC, matching Fig 1J).",
                    "status": "partial_subcluster_max_log2fc_sampled_bg",
                },
                "D": {
                    "script": ref("src/panels/sfig02/sfig02_D.R"),
                    "panel_pdf": ref("runs/panels/sfig02/sfig02_D.pdf"),
                    "inputs": [ref("data_small/syn_harmony_thin.rds")],
                    "columns_or_pathways": ["Synovium UMAP feature plots: IL7R, CD14, MCAM, CD79A, FLT1, PDGFRA"],
                    "statistical_method": "2x3 uniform-square feature UMAPs.",
                    "status": "replicated_full",
                },
                "E": {
                    "script": ref("src/panels/sfig02/sfig02_E.R"),
                    "panel_pdf": ref("runs/panels/sfig02/sfig02_E.pdf"),
                    "inputs": [ref("data_small/pb_mye_thin.rds")],
                    "columns_or_pathways": ["PB myeloid UMAP (61,621 cells) by frozen PB diseases"],
                    "statistical_method": "Harmony UMAP colored by PB disease group.",
                    "status": "replicated_full_frozen_scope",
                },
                "F": {
                    "script": ref("src/panels/sfig02/sfig02_F.R"),
                    "panel_pdf": ref("runs/panels/sfig02/sfig02_F.pdf"),
                    "inputs": [ref("data_small/pb_mye_thin.rds")],
                    "columns_or_pathways": ["PB myeloid S100A8 & FCGR3A feature UMAPs (BATF3 absent from frozen expr_key)"],
                    "statistical_method": "Stacked uniform-square feature UMAPs on available frozen markers.",
                    "status": "partial_replication_available_markers",
                },
                "G": {
                    "script": ref("src/panels/sfig02/sfig02_G.R"),
                    "panel_pdf": ref("runs/panels/sfig02/sfig02_G.pdf"),
                    "inputs": [ref("data_small/similarity_trees.rds")],
                    "columns_or_pathways": ["similarity_trees.rds$PB_Myeloid$hclust (Top 20 markers Pearson distance)"],
                    "statistical_method": "L2 native ape::as.phylo + ggraph/igraph unrooted similarity tree.",
                    "status": "replicated_full",
                },
                "H": {
                    "script": ref("src/panels/sfig02/sfig02_H.R"),
                    "panel_pdf": ref("runs/panels/sfig02/sfig02_H.pdf"),
                    "inputs": [ref("data_small/s_wave2to4_subcluster_markers_summary.tsv")],
                    "columns_or_pathways": ["15 frozen PB_Myeloid contract markers x 12 subclusters (mean_expr, pct_exp)"],
                    "statistical_method": "DotPlot of available 15 frozen contract markers across 12 PB myeloid subclusters.",
                    "status": "partial_replication_15_frozen_markers",
                },
            },
        },
        "sfig03": {
            "figure_id": "sfig03",
            "paper_json_id": "sfig03-12967-2026-8075-moesm1-e",
            "original_figure": "Supplementary Fig. 3 (6 sweeps + 1 boxplot)",
            "compositor": ref("src/figures/compose_sfig03.py"),
            "companion_notes": ref("runs/sfig03_notes.md"),
            "outputs": fig_outputs("sfig03"),
            "excluded_slots": {
                "D": {"status": "excluded_partial_replication_approved", "reason": "E-MTAB-8322 frozen excluded per Owner e1286."}
            },
            "panels": {
                "A": {"script": ref("src/panels/sfig03/sfig03_A.R"), "panel_pdf": ref("runs/panels/sfig03/sfig03_A.pdf"), "inputs": [ref("data_small/rogue_summary.tsv")], "columns_or_pathways": ["PB_Myeloid: n_cells_used=6,001/61,621 stratified_by_dataset_cap_6000_seed42; n_below_0.9=0..1; n_clusters_median_below_0.9=0"], "statistical_method": "ROGUE resolution sweep 0.1..1.0.", "status": "replicated_full_stratified_cap6000"},
                "B": {"script": ref("src/panels/sfig03/sfig03_B.R"), "panel_pdf": ref("runs/panels/sfig03/sfig03_B.pdf"), "inputs": [ref("data_small/rogue_summary.tsv")], "columns_or_pathways": ["Synovium_Myeloid: n_cells_used=6,019/42,634; n_below_0.9=0..2; n_clusters_median_below_0.9=0"], "statistical_method": "ROGUE resolution sweep 0.1..1.0.", "status": "replicated_full_stratified_cap6000"},
                "C": {"script": ref("src/panels/sfig03/sfig03_C.R"), "panel_pdf": ref("runs/panels/sfig03/sfig03_C.pdf"), "inputs": [ref("data_small/rogue_summary.tsv")], "columns_or_pathways": ["PB_TNK: n_cells_used=6,021/233,323; n_below_0.9=0..1; n_clusters_median_below_0.9=0..1"], "statistical_method": "ROGUE resolution sweep 0.1..1.0.", "status": "replicated_full_stratified_cap6000"},
                "E": {"script": ref("src/panels/sfig03/sfig03_E.R"), "panel_pdf": ref("runs/panels/sfig03/sfig03_E.pdf"), "inputs": [ref("data_small/rogue_summary.tsv")], "columns_or_pathways": ["Val_GSE243917: n_cells_used=6,012/7,324; n_below_0.9=0..2; n_clusters_median_below_0.9=0"], "statistical_method": "ROGUE resolution sweep 0.1..1.0.", "status": "replicated_full_stratified_cap6000"},
                "F": {"script": ref("src/panels/sfig03/sfig03_F.R"), "panel_pdf": ref("runs/panels/sfig03/sfig03_F.pdf"), "inputs": [ref("data_small/rogue_summary.tsv")], "columns_or_pathways": ["Val_GSE134420: n_cells_used=6,000/15,483; n_below_0.9=0..2; n_clusters_median_below_0.9=0..1"], "statistical_method": "ROGUE resolution sweep 0.1..1.0.", "status": "replicated_full_stratified_cap6000"},
                "G": {"script": ref("src/panels/sfig03/sfig03_G.R"), "panel_pdf": ref("runs/panels/sfig03/sfig03_G.pdf"), "inputs": [ref("data_small/rogue_res_list.rds"), ref("data_small/rogue_summary.tsv")], "columns_or_pathways": ["Synovium_TNK res=0.5 per-cluster ROGUE (n_cells_used=6,044/49,259, median_rogue=0.9560..0.9621)"], "statistical_method": "Per-cluster ROGUE boxplot + jitter at resolution 0.5.", "status": "replicated_full_stratified_cap6000"},
            },
        },
        "sfig04": {
            "figure_id": "sfig04",
            "paper_json_id": "sfig04-12967-2026-8075-moesm1-e",
            "original_figure": "Supplementary Fig. 4 (A-B)",
            "compositor": ref("src/figures/compose_sfig04.py"),
            "companion_notes": ref("runs/sfig04_notes.md"),
            "outputs": fig_outputs("sfig04"),
            "excluded_slots": {},
            "evaluation_mode": "in_atlas_signature_replay_infold_FindMarkers_AUCell",
            "panels": {
                "A": {"script": ref("src/panels/sfig04/sfig04_A.R"), "panel_pdf": ref("runs/panels/sfig04/sfig04_A.pdf"), "inputs": [ref("data_small/s6_lodo_metrics.tsv"), ref("runs/s6_lodo_fold_audit.json")], "columns_or_pathways": ["PB_Myeloid 7 held-out folds x 3 Log2FC thresholds (0.1/0.2/0.3) in-atlas signature replay AUROC (donor_overlap=0)"], "statistical_method": "L1 native ComplexHeatmap::Heatmap with centered bottom colorbar.", "status": "replicated_full_frozen_scope"},
                "B": {"script": ref("src/panels/sfig04/sfig04_B.R"), "panel_pdf": ref("runs/panels/sfig04/sfig04_B.pdf"), "inputs": [ref("data_small/lodo_roc_pr.rds"), ref("data_small/s6_lodo_metrics.tsv")], "columns_or_pathways": ["PB_Myeloid 7 held-out Precision-Recall curves at Log2FC >= 0.2 + exact auprc_tiesafe & pos_prevalence_baseline"], "statistical_method": "2x4 Precision-Recall curve grid with exact positive-class prevalence baselines.", "status": "replicated_full_frozen_scope"},
            },
        },
        "sfig05": {
            "figure_id": "sfig05",
            "paper_json_id": "sfig05-12967-2026-8075-moesm1-e",
            "original_figure": "Supplementary Fig. 5 (A-F)",
            "compositor": ref("src/figures/compose_sfig05.py"),
            "companion_notes": ref("runs/sfig05_notes.md"),
            "outputs": fig_outputs("sfig05"),
            "excluded_slots": {},
            "panels": {
                "A": {"script": ref("src/panels/sfig05/sfig05_A.R"), "panel_pdf": ref("runs/panels/sfig05/sfig05_A.pdf"), "inputs": [ref("data_small/s7_gobp_unique_top5.tsv")], "columns_or_pathways": ["45 unique Top-5 GO-BP enrichment rows across PB myeloid subclusters (-Log10(P.adjust))"], "statistical_method": "Faceted right-strip lollipop plot.", "status": "replicated_full"},
                "B": {"script": ref("src/panels/sfig05/sfig05_B.R"), "panel_pdf": ref("runs/panels/sfig05/sfig05_B.pdf"), "inputs": [ref("data_small/s_wave2to4_pb_mye_contract.tsv.gz")], "columns_or_pathways": ["PB myeloid TNFSF14 expression UMAP (n=61,621)"], "statistical_method": "Feature UMAP in viridis palette.", "status": "replicated_full"},
                "C": {"script": ref("src/panels/sfig05/sfig05_C.R"), "panel_pdf": ref("runs/panels/sfig05/sfig05_C.pdf"), "inputs": [ref("data_small/aucell_scores_thin.rds")], "columns_or_pathways": ["PB_Myeloid REACTOME_SPHINGOLIPID_METABOLISM AUCell across 12 subclusters"], "statistical_method": "L1 native gghalves half-violin + boxplot + Kruskal-Wallis test.", "status": "replicated_full"},
                "D": {"script": ref("src/panels/sfig05/sfig05_D.R"), "panel_pdf": ref("runs/panels/sfig05/sfig05_D.pdf"), "inputs": [ref("data_small/aucell_scores_thin.rds")], "columns_or_pathways": ["PB_Myeloid REACTOME_CELLULAR_SENESCENCE AUCell across 12 subclusters"], "statistical_method": "L1 native gghalves half-violin + boxplot + Kruskal-Wallis test.", "status": "replicated_full"},
                "E": {"script": ref("src/panels/sfig05/sfig05_E.R"), "panel_pdf": ref("runs/panels/sfig05/sfig05_E.pdf"), "inputs": [ref("data_small/s12_bulk_scores.tsv"), ref("data_small/s12_group_wilcox.tsv")], "columns_or_pathways": ["GSE93272 (Healthy n=43 vs RA n=232) PB_CNBP_mono bulk ssGSEA (P=5.36e-6, exact 5.3637e-6)"], "statistical_method": "Boxplot + jitter + exact two-sided Wilcoxon P.", "status": "replicated_full"},
                "F": {"script": ref("src/panels/sfig05/sfig05_F.R"), "panel_pdf": ref("runs/panels/sfig05/sfig05_F.pdf"), "inputs": [ref("data_small/s12_glm_risk_genes.tsv")], "columns_or_pathways": ["5-cohort binomial GLM risk genes (is_risk_p05 == TRUE; post-fit EPV=8/11/15/16/43; GSE25101 1 separation_flag row disclosed in notes)"], "statistical_method": "L2 native ComplexHeatmap::UpSet(mode='distinct') with pastel left set-size bars & integer intersection counts.", "status": "replicated_full_epv_audited"},
            },
        },
        "sfig06": {
            "figure_id": "sfig06",
            "paper_json_id": "sfig06-12967-2026-8075-moesm1-e",
            "original_figure": "Supplementary Fig. 6 (A-I)",
            "compositor": ref("src/figures/compose_sfig06.py"),
            "companion_notes": ref("runs/sfig06_notes.md"),
            "outputs": fig_outputs("sfig06"),
            "excluded_slots": {
                "SDY2213_RA_4_slides": {"status": "excluded_gated_access", "reason": "ImmPort SDY2213 4 RA Visium slides excluded per Gate 1 Option B."}
            },
            "panels": {
                "A": {"script": ref("src/panels/sfig06/sfig06_A.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_A.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")], "columns_or_pathways": ["Synovium myeloid UMAP (42,634 cells) by AS, OA, PsA, RA (IA absent per e1286)"], "statistical_method": "Harmony UMAP colored by disease.", "status": "replicated_full_frozen_scope"},
                "B": {"script": ref("src/panels/sfig06/sfig06_B.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_B.pdf"), "inputs": [ref("data_small/syn_mye_thin.rds"), ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")], "columns_or_pathways": ["Synovium myeloid 5 available markers (CD14, C1QB, CD163, CNBP, SPP1; FCGR3A/S100B/BATF3 absent from 8-cohort intersection)"], "statistical_method": "2x3 uniform-square feature UMAP grid.", "status": "partial_replication_available_markers"},
                "C": {"script": ref("src/panels/sfig06/sfig06_C.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_C.pdf"), "inputs": [ref("data_small/s_wave2to4_subcluster_markers_summary.tsv")], "columns_or_pathways": ["17 frozen Synovium_Myeloid contract markers x 8 subclusters"], "statistical_method": "DotPlot of available 17 frozen contract markers.", "status": "partial_replication_17_frozen_markers"},
                "D": {"script": ref("src/panels/sfig06/sfig06_D.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_D.pdf"), "inputs": [ref("data_small/aucell_scores_thin.rds")], "columns_or_pathways": ["Synovium_Myeloid CNBP_SIGNATURE AUCell across 8 subclusters"], "statistical_method": "L1 native ggridges::geom_density_ridges_gradient + red dashed median + KW P.", "status": "replicated_full"},
                "E": {"script": ref("src/panels/sfig06/sfig06_E.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_E.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")], "columns_or_pathways": ["9 available macrophage markers across SynMye_0,2,4,5 (MERTK/MRC1/ID2/TREM2/FOLR2/CD48/ISG15/CLEC10A absent from frozen contract subset)"], "statistical_method": "Blue-gradient macrophage-subset DotPlot.", "status": "partial_replication_available_markers"},
                "F": {"script": ref("src/panels/sfig06/sfig06_F.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_F.pdf"), "inputs": [ref("data_small/s8_syn_mye_gobp_backfill.tsv.gz")], "columns_or_pathways": ["Synovium_Myeloid GOBP_ACUTE_INFLAMM AUCell (42,634 cells)"], "statistical_method": "Violin + jitter + boxplot + dashed mean trend + KW P.", "status": "replicated_full"},
                "G": {"script": ref("src/panels/sfig06/sfig06_G.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_G.pdf"), "inputs": [ref("data_small/s6_lodo_metrics.tsv")], "columns_or_pathways": ["8-fold Synovium_Myeloid in-atlas signature replay LODO AUROC (0.1/0.2/0.3)"], "statistical_method": "L1 native ComplexHeatmap::Heatmap horizontal layout + centered bottom colorbar.", "status": "replicated_full_frozen_scope"},
                "H": {"script": ref("src/panels/sfig06/sfig06_H.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_H.pdf"), "inputs": [ref("data_small/s13_visium_spots_spatial_ssgsea.tsv.gz")], "columns_or_pathways": ["GSM7146857 (CNBP+ mac n=1 vs T/NK cell n=306) & GSM7146858 (CNBP+ mac n=23 vs T/NK cell n=351) log1p Cell2location T/NK abundance descriptive threshold diagnostic"], "statistical_method": "Descriptive distribution plot only (zero inferential test / zero P-value: grouping and plotted abundance share T/NK threshold and GSM7146857 has n=1).", "status": "descriptive_threshold_diagnostic_no_inferential_test"},
                "I": {"script": ref("src/panels/sfig06/sfig06_I.R"), "panel_pdf": ref("runs/panels/sfig06/sfig06_I.pdf"), "inputs": [ref("data_small/s13_visium_spots_spatial_ssgsea.tsv.gz")], "columns_or_pathways": ["GSM7146857 & GSM7146858 CNBP_CD68 geometric-mean co-expression (CNBP+ Mac vs Other myeloid)"], "statistical_method": "Boxplot + two-sided Wilcoxon test on 2 public PsA Visium slides.", "status": "replicated_full_psa_2slides"},
            },
        },
        "sfig07": {
            "figure_id": "sfig07",
            "paper_json_id": "sfig07-12967-2026-8075-moesm1-e",
            "original_figure": "Supplementary Fig. 7 (A-H)",
            "compositor": ref("src/figures/compose_sfig07.py"),
            "companion_notes": ref("runs/sfig07_notes.md"),
            "outputs": fig_outputs("sfig07"),
            "excluded_slots": {
                "SDY2213_RA_4_slides": {"status": "excluded_gated_access", "reason": "ImmPort SDY2213 4 RA Visium slides excluded per Gate 1 Option B."}
            },
            "panels": {
                "A": {"script": ref("src/panels/sfig07/sfig07_A.R"), "panel_pdf": ref("runs/panels/sfig07/sfig07_A.pdf"), "inputs": [ref("data_small/s13_visium_spots_spatial_ssgsea.tsv.gz")], "columns_or_pathways": ["GSM7146857 & GSM7146858 ssgsea_ACUTE_INFLAMMATION (CNBP+ Mac vs Other myeloid)"], "statistical_method": "L1 native gghalves half-violin + boxplot + jitter + Wilcoxon P on 2 public PsA slides.", "status": "replicated_full_psa_2slides"},
                "B": {"script": ref("src/panels/sfig07/sfig07_B.R"), "panel_pdf": ref("runs/panels/sfig07/sfig07_B.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")], "columns_or_pathways": ["Synovium_Myeloid HALLMARK_GLYCOLYSIS AUCell across 8 subclusters sorted descending"], "statistical_method": "L1 native gghalves half-violin + jitter + boxplot + KW P.", "status": "replicated_full"},
                "C": {"script": ref("src/panels/sfig07/sfig07_C.R"), "panel_pdf": ref("runs/panels/sfig07/sfig07_C.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")], "columns_or_pathways": ["Synovium_Myeloid LDHB expression UMAP"], "statistical_method": "Feature UMAP in green-yellow-crimson palette.", "status": "replicated_full"},
                "D": {"script": ref("src/panels/sfig07/sfig07_D.R"), "panel_pdf": ref("runs/panels/sfig07/sfig07_D.pdf"), "inputs": [ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")], "columns_or_pathways": ["Synovium_Myeloid LDHA expression across 8 subclusters"], "statistical_method": "Outlier-free boxplot + Kruskal-Wallis test.", "status": "replicated_full"},
                "E": {"script": ref("src/panels/sfig07/sfig07_E.R"), "panel_pdf": ref("runs/panels/sfig07/sfig07_E.pdf"), "inputs": [ref("data_small/s10_cytotrace2_syn_mye.tsv")], "columns_or_pathways": ["Full-model CytoTRACE2_Score across synovial monocyte subclusters (EML4+, CCL4+, APOBEC3A+)"], "statistical_method": "L1 native gghalves half-violin + jitter + boxplot + KW P.", "status": "replicated_full"},
                "F": {"script": ref("src/panels/sfig07/sfig07_F.R"), "panel_pdf": ref("runs/panels/sfig07/sfig07_F.pdf"), "inputs": [ref("data_small/syn_mye_monocle3_cds.rds"), ref("data_small/slingshot_sds.rds"), ref("data_small/s10_monocle3_pseudotime.tsv"), ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")], "columns_or_pathways": ["Left: native Monocle3 pseudotime + principal_graph; Right: native Slingshot 3-lineage slingCurves()"], "statistical_method": "L2 native Monocle3 + Slingshot dual uniform-square trajectory UMAPs.", "status": "replicated_full"},
                "G": {"script": ref("src/panels/sfig07/sfig07_G.R"), "panel_pdf": ref("runs/panels/sfig07/sfig07_G.pdf"), "inputs": [ref("data_small/s10_monocle3_pseudotime.tsv"), ref("data_small/s_wave2to4_syn_mye_contract.tsv.gz")], "columns_or_pathways": ["PKM & LDHA smoothed Monocle3 pseudotime curves + 8-subcluster ggridges density"], "statistical_method": "Aligned 3-row trajectory curves + density ridges.", "status": "replicated_full"},
                "H": {"script": ref("src/panels/sfig07/sfig07_H.R"), "panel_pdf": ref("runs/panels/sfig07/sfig07_H.pdf"), "inputs": [ref("data_small/s14_spottedpy_native_distances_raw.tsv"), ref("data_small/s14_spottedpy_ssgsea_distances_raw.tsv")], "columns_or_pathways": ["GSM7146857 & GSM7146858 native SpottedPy 0.1.3 min distances (CNBP+ Mac hotspots vs coldspots to sig_GLYCOLYSIS_MYC_hot & ssgsea_ACUTE_INFLAMMATION_hot)"], "statistical_method": "L1 native gghalves half-violin + median/IQR pointrange + Wilcoxon P on 2 public PsA slides.", "status": "partial_replication_psa_2slides_available_hotspots"},
            },
        },
    }

    selected = None
    if "--figs" in sys.argv:
        i = sys.argv.index("--figs")
        if i + 1 < len(sys.argv):
            selected = set(sys.argv[i + 1].split(","))

    for fid, payload in payloads.items():
        if selected is not None and fid not in selected:
            continue
        full_doc = {**common_meta, **payload}
        out_path = root / "figures" / f"{fid}_source.json"
        out_path.write_text(json.dumps(full_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"[SOURCE_JSON] {out_path} ({len(payload['panels'])} panels, pdf={payload['outputs']['pdf']['width_in']}x{payload['outputs']['pdf']['height_in']} in, pages={payload['outputs']['pdf']['pages']})")


if __name__ == "__main__":
    main()
