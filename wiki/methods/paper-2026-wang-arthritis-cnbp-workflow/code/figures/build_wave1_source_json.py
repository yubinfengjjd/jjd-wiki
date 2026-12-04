#!/usr/bin/env python3
"""
Generate machine-verifiable figures/fig01_source.json .. fig04_source.json for Wave 1 (fig01-fig04, Plan A Full Backfill).
Computes live SHA-256 digests of every frozen input, panel script, rendered PDF/PNG, and companion notes file.
Zero hardcoded local paths: resolves PAPER_ROOT via environment or relative script location.
"""
from __future__ import annotations

import hashlib
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path
import yaml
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

    fig03_h_edges_path = root / "runs" / "panels" / "fig03" / "fig03_H_edges.json"
    fig03_h_edges = json.loads(fig03_h_edges_path.read_text(encoding="utf-8"))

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
        "cohort_scope_freeze": "e1286 frozen 12-cohort discovery atlas (80 samples, 615,986 cells: PB=334,914 across 7 cohorts, Synovium=281,072 across 8 cohorts; SRP330356, GSE194315, E-MTAB-11791, and SDY2213 excluded per Gate 1 Option B) + Plan A full internal backfill",
        "scale_factor": 1.000000,
        "canvas_purity_iron_law_7a": "Zero uninvited grey disclaimers on figure canvas; all caveats/gaps documented in companion_notes_path and this source.json.",
    }

    figures_payload = {
        "fig01": {
            "figure_id": "fig01",
            "original_figure": "Fig. 1",
            "compositor": ref("src/figures/compose_fig01.py"),
            "companion_notes": ref("runs/fig01_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/fig01.pdf"), **pdf_meta(root / "figures" / "fig01.pdf")},
                "png": ref("figures/fig01.png"),
                "side_by_side": ref("review/fig01_side_by_side.png"),
                "contact_sheet": ref("review/panels/fig01_contact_sheet.png"),
            },
            "excluded_slots": {
                "A": {
                    "status": "excluded_schematic",
                    "reason": "Anatomical study-design overview diagram excluded from computational replication per paper-replication Gate 1 rules; slot preserved honestly without fabrication.",
                }
            },
            "panels": {
                "B": {
                    "script": ref("src/panels/fig01/fig01_B.R"),
                    "inputs": [ref("data_small/pb_harmony_thin.rds"), ref("data_small/syn_harmony_thin.rds")],
                    "columns_or_pathways": ["meta$disease (PB=334,914; Synovium=281,072)"],
                    "statistical_method": "Exact cell count tabulation stacked by tissue compartment (PB vs Synovium); IA absent from frozen 12-cohort atlas.",
                    "status": "replicated_full_frozen_scope",
                },
                "C": {
                    "script": ref("src/panels/fig01/fig01_C.R"),
                    "inputs": [ref("data_small/pb_harmony_thin.rds"), ref("data_small/syn_harmony_thin.rds")],
                    "columns_or_pathways": ["meta$disease pooled across 615,986 cells"],
                    "statistical_method": "Exact percentage breakdown across pooled PB + Synovium cells; IA excluded per e1286.",
                    "status": "replicated_full_frozen_scope",
                },
                "D": {
                    "script": ref("src/panels/fig01/fig01_D.R"),
                    "inputs": [ref("data_small/pb_harmony_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "meta$cluster (B, Myeloid, T/NK, Other)"],
                    "statistical_method": "Harmony UMAP colored by PB major lineages (334,914 cells; deterministic stratified display sample).",
                    "status": "replicated_full",
                },
                "E": {
                    "script": ref("src/panels/fig01/fig01_E.R"),
                    "inputs": [ref("data_small/pb_harmony_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "meta$disease -> Arthritis / Healthy / TNF"],
                    "statistical_method": "2D KDE cell density on PB UMAP with dashed lineage envelopes (magma palette).",
                    "status": "replicated_full",
                },
                "F": {
                    "script": ref("src/panels/fig01/fig01_F.R"),
                    "inputs": [ref("data_small/pb_harmony_thin.rds")],
                    "columns_or_pathways": ["meta$disease", "meta$cluster (B, Myeloid, Other, T/NK)"],
                    "statistical_method": "Top exact cell counts per PB disease + bottom stacked lineage proportions with alluvial ribbons.",
                    "status": "replicated_full",
                },
                "G": {
                    "script": ref("src/panels/fig01/fig01_G.R"),
                    "inputs": [ref("data_small/syn_harmony_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "meta$cluster (Myeloid, Stromal, T/NK)"],
                    "statistical_method": "Harmony UMAP of 281,072 Synovium cells; B, Endothelial, Other absent as separate lineages in frozen syn_harmony_thin.rds.",
                    "status": "partial_frozen_3_synovium_lineages",
                },
                "H": {
                    "script": ref("src/panels/fig01/fig01_H.R"),
                    "inputs": [ref("data_small/syn_harmony_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "meta$disease (AS, OA, PsA, RA)"],
                    "statistical_method": "Layered filled 2D KDE contours (stat_density_2d geom='polygon', alpha=after_stat(level)) per Synovium disease; IA absent.",
                    "status": "replicated_full_frozen_scope",
                },
                "I": {
                    "script": ref("src/panels/fig01/fig01_I.R"),
                    "inputs": [ref("data_small/syn_harmony_thin.rds")],
                    "columns_or_pathways": ["meta$disease (AS, OA, PsA, RA)", "meta$cluster (T/NK, Stromal, Myeloid)"],
                    "statistical_method": "3-axis polar radar of Synovium lineage proportions across frozen diseases; B/Endothelial/Other and IA transparently omitted (absent from frozen atlas).",
                    "status": "partial_frozen_3_synovium_lineages",
                },
                "J": {
                    "script": ref("src/panels/fig01/fig01_J.R"),
                    "inputs": [ref("data_small/s6_major_cluster_volcano.tsv.gz"), ref("data_small/syn_harmony_thin.rds")],
                    "columns_or_pathways": ["s6_major_cluster_volcano.tsv.gz (Synovium fine subclusters 0..32 one-vs-rest DEG mapped to majority T/NK, Myeloid, Stromal; 26,400 sampled background rows in Synovium [800 background_sample x 33 clusters] + top200_up/down)", "avg_log2FC (max positive subcluster log2FC per gene per lineage), p_val_adj"],
                    "statistical_method": "Fine-subcluster one-vs-rest differential expression mapped to majority Synovium major_lineage (T/NK, Myeloid, Stromal), taking max positive avg_log2FC across constituent subclusters per gene (y-axis honestly labeled 'Max subcluster Log2 FC'), with 26,400 sampled background points in Synovium and Top-5 canonical markers labeled per lineage.",
                    "status": "partial_subcluster_max_log2fc_sampled_bg",
                },
                "K": {
                    "script": ref("src/panels/fig01/fig01_K.R"),
                    "inputs": [ref("data_small/pb_harmony_thin.rds"), ref("data_small/syn_harmony_thin.rds")],
                    "columns_or_pathways": ["PB (334,914 cells) vs Synovium (281,072 cells) pooled lineage proportions"],
                    "statistical_method": "Slopegraph + top composition donut rings across tissue-pooled denominators; B/Other exist only in PB and Stromal only in Synovium (Endothelial absent).",
                    "status": "partial_frozen_shared_lineages",
                },
            },
        },
        "fig02": {
            "figure_id": "fig02",
            "original_figure": "Fig. 2",
            "compositor": ref("src/figures/compose_fig02.py"),
            "companion_notes": ref("runs/fig02_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/fig02.pdf"), **pdf_meta(root / "figures" / "fig02.pdf")},
                "png": ref("figures/fig02.png"),
                "side_by_side": ref("review/fig02_side_by_side.png"),
                "contact_sheet": ref("review/panels/fig02_contact_sheet.png"),
            },
            "excluded_slots": {},
            "panels": {
                "A": {
                    "script": ref("src/panels/fig02/fig02_A.R"),
                    "inputs": [ref("data_small/pb_mye_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "meta$subcluster (PBMye_0..PBMye_11, n=61,621)"],
                    "statistical_method": "PB myeloid UMAP colored by 12 Stage 5 Harmony subclusters (PBMye_10 = CNBP+ mono, n=224).",
                    "status": "replicated_full",
                },
                "B": {
                    "script": ref("src/panels/fig02/fig02_B.R"),
                    "inputs": [ref("data_small/roe_tables.rds")],
                    "columns_or_pathways": ["roe_tables.rds$PB_Myeloid$roe", "roe_tables.rds$PB_Myeloid$observed"],
                    "statistical_method": "L1 native ComplexHeatmap::Heatmap + aligned top/left proportion bars; Log2(Ro/e) with NA cells in grey.",
                    "status": "replicated_full",
                },
                "C": {
                    "script": ref("src/panels/fig02/fig02_C.R"),
                    "inputs": [ref("data_small/donor_prop_by_cluster.tsv"), ref("data_small/donor_prop_stats.tsv")],
                    "columns_or_pathways": ["compartment=='PB_Myeloid' & cluster=='PBMye_10'", "donor_id deduplicated"],
                    "statistical_method": "Unique-donor proportions: Arthritis (n=37 unique donors from 43 rows; 6 paired JIA/JIA+TNF donors averaged), Healthy (n=7), TNF (Healthy+TNF n=2 paired with Healthy). Two-tailed unpaired Wilcoxon ONLY on disjoint Arthritis vs Healthy (P=0.520); TNF contrasts marked descriptive (n=2 paired / n=2 desc.). Stage 5 paired sign-flip permutation across 8 GSE205095 Null vs TNF donors yields perm_p=0.7942.",
                    "status": "replicated_full_donor_audited",
                },
                "D": {
                    "script": ref("src/panels/fig02/fig02_D.R"),
                    "inputs": [ref("data_small/roe_tables.rds")],
                    "columns_or_pathways": ["roe_tables.rds$PB_Myeloid (PBMye_10 vs Healthy)"],
                    "statistical_method": "Approved chi-square test (chisq.test(correct=FALSE), NOT Fisher) on 2x2 cell counts matching roe_tables.rds; zero-cell TNF shown honestly as hollow NA (0 cells) at y=0.",
                    "status": "replicated_full",
                },
                "E": {
                    "script": ref("src/panels/fig02/fig02_E.R"),
                    "inputs": [ref("data_small/aucell_scores_thin.rds"), ref("data_small/pb_mye_thin.rds")],
                    "columns_or_pathways": ["REACTOME_SPHINGOLIPID_METABOLISM", "PBMye_3 + PBMye_4 (GA high) vs others (GA low)"],
                    "statistical_method": "Split half-violin + boxplot; two-tailed Wilcoxon rank-sum test.",
                    "status": "replicated_full",
                },
                "F": {
                    "script": ref("src/panels/fig02/fig02_F.R"),
                    "inputs": [ref("runs/gse211783_age_audit_receipt.json")],
                    "columns_or_pathways": ["Machine audit verdict = external_unavailable_verified (moesm2_table_s1_has_age_column = false, GEO age_lines = [])"],
                    "statistical_method": "Minimalist external-unavailable placeholder (ZERO disease-group substitution for donor age).",
                    "status": "external_unavailable_verified",
                },
                "G": {
                    "script": ref("src/panels/fig02/fig02_G.R"),
                    "inputs": [ref("data_small/s10_cytotrace2_pb_mye.tsv"), ref("data_small/pb_mye_thin.rds")],
                    "columns_or_pathways": ["CytoTRACE2_Score (full-model cytotrace2-py, 12,534 genes x 61,621 cells)"],
                    "statistical_method": "L1 native ggridges::geom_density_ridges + Kruskal-Wallis test across 12 PB myeloid subclusters.",
                    "status": "replicated_full",
                },
                "H": {
                    "script": ref("src/panels/fig02/fig02_H.R"),
                    "inputs": [ref("data_small/aucell_scores_thin.rds"), ref("data_small/pb_mye_thin.rds")],
                    "columns_or_pathways": ["REACTOME_CELLULAR_SENESCENCE"],
                    "statistical_method": "L1 native gghalves::geom_half_violin + inner boxplot + Kruskal-Wallis test.",
                    "status": "replicated_full",
                },
                "I": {
                    "script": ref("src/panels/fig02/fig02_I.R"),
                    "inputs": [ref("data_small/pb_mye_thin.rds")],
                    "columns_or_pathways": ["expr_key['ICAM1', ] across 12 PB myeloid subclusters"],
                    "statistical_method": "Subcluster violin expression distribution.",
                    "status": "replicated_full",
                },
                "J": {
                    "script": ref("src/panels/fig02/fig02_J.R"),
                    "inputs": [ref("data_small/pb_mye_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "expr_key['CSRNP1', ]"],
                    "statistical_method": "PB myeloid UMAP colored by normalized CSRNP1 expression.",
                    "status": "replicated_full",
                },
                "K": {
                    "script": ref("src/panels/fig02/fig02_K.R"),
                    "inputs": [ref("data_small/s9_tf_extended_pb_mye_cells.tsv.gz"), ref("runs/s9_tf_coverage_audit.json")],
                    "columns_or_pathways": ["CSRNP1 per-cell DoRothEA A-E VIPER NES (61,621 cells, 155 regulon targets)"],
                    "statistical_method": "Outlier-free boxplot of real CSRNP1 regulon activity across all 12 PB myeloid subclusters + Kruskal-Wallis test (P < 2.2e-16).",
                    "status": "replicated_full",
                },
                "L": {
                    "script": ref("src/panels/fig02/fig02_L.R"),
                    "inputs": [ref("data_small/pb_cnbp_gseaResult.rds"), ref("data_small/pb_cnbp_gobp_inflamm_gseaResult.rds")],
                    "columns_or_pathways": [
                        "HALLMARK_INFLAMMATORY_RESPONSE (pb_cnbp_gseaResult.rds: NES=-1.397, P=0.011, padj=0.036)",
                        "GOBP_INFLAMMATORY_RESPONSE (pb_cnbp_gobp_inflamm_gseaResult.rds: setSize=648, maxGSSize=1200, NES=-1.055, P=0.257, padj=0.257)",
                    ],
                    "statistical_method": "L2 native GseaVis::gseaNb(subPlot=2) executed separately on each frozen gseaResult S4 object (preserving each object's own exact @geneList without mixing ranking metrics) with exact negative NES preserved.",
                    "status": "replicated_full_exact_original_pathways",
                },
                "M": {
                    "script": ref("src/panels/fig02/fig02_M.R"),
                    "inputs": [ref("data_small/s9_tf_extended_viper.tsv"), ref("data_small/dorothea_viper_nes.rds"), ref("runs/s9_tf_coverage_audit.json")],
                    "columns_or_pathways": [
                        "Exact 6 original paper TFs: IKZF3, BCL11B, TCF7L2, TBX21, MYBL1, PITX2 (DoRothEA A-E)",
                        "5 official MSigDB C5:GO:BP pathways: GOBP_REGULATION_OF_T_CELL_ACTIVATION, GOBP_T_CELL_ACTIVATION, GOBP_POSITIVE_REGULATION_OF_CELL_CELL_ADHESION, GOBP_POSITIVE_REGULATION_OF_LEUKOCYTE_CELL_CELL_ADHESION, GOBP_T_CELL_RECEPTOR_SIGNALING_PATHWAY",
                    ],
                    "statistical_method": "L1 native circlize 180-degree horseshoe ring linking the exact 6 original paper TFs (dorothea_hs A-E) to their top 20 multi-pathway target genes.",
                    "status": "replicated_full_exact_6_original_tfs",
                },
                "N": {
                    "script": ref("src/panels/fig02/fig02_N.R"),
                    "inputs": [ref("data_small/s9_tf_extended_viper.tsv"), ref("data_small/dorothea_viper_nes.rds")],
                    "columns_or_pathways": ["Exact 6 original paper TFs in original order: BCL11B, IKZF3, MYBL1, PITX2, TBX21, TCF7L2 across PBMye_0..11"],
                    "statistical_method": "Full-cell (61,621/61,621) cluster-mean VIPER regulon activity profile merging s9_tf_extended_viper.tsv (A-E) + dorothea_viper_nes.rds (A-C).",
                    "status": "replicated_full_exact_6_original_tfs",
                },
            },
        },
        "fig03": {
            "figure_id": "fig03",
            "original_figure": "Fig. 3 (A-H)",
            "compositor": ref("src/figures/compose_fig03.py"),
            "companion_notes": ref("runs/fig03_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/fig03.pdf"), **pdf_meta(root / "figures" / "fig03.pdf")},
                "png": ref("figures/fig03.png"),
                "side_by_side": ref("review/fig03_side_by_side.png"),
                "contact_sheet": ref("review/panels/fig03_contact_sheet.png"),
            },
            "excluded_slots": {
                "I": {
                    "status": "excluded_imaging",
                    "reason": "Clinical X-ray and H&E histology panels excluded per Gate 1; never fabricated.",
                },
                "J": {
                    "status": "excluded_imaging",
                    "reason": "Multiplex immunofluorescence (mIF) microscopy panels excluded per Gate 1; never fabricated.",
                },
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/fig03/fig03_A.R"),
                    "inputs": [ref("data_small/syn_mye_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "meta$subcluster (SynMye_0..SynMye_7, n=42,634; SynMye_4=CNBP+ mac n=3,077)"],
                    "statistical_method": "Synovium myeloid Harmony UMAP colored by 8 Stage 5 subclusters.",
                    "status": "replicated_full",
                },
                "B": {
                    "script": ref("src/panels/fig03/fig03_B.R"),
                    "inputs": [ref("data_small/similarity_trees.rds")],
                    "columns_or_pathways": ["similarity_trees.rds$Synovium_Myeloid$hclust (Top 20 markers Pearson correlation distance)"],
                    "statistical_method": "L1 native ape::as.phylo + ggraph/igraph unrooted radial similarity tree with lineage hulls.",
                    "status": "replicated_full",
                },
                "C": {
                    "script": ref("src/panels/fig03/fig03_C.R"),
                    "inputs": [ref("data_small/syn_mye_thin.rds"), ref("data_small/aucell_scores_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "CNBP_SIGNATURE AUCell score"],
                    "statistical_method": "Synovium myeloid UMAP colored by PB-derived CNBP+ monocyte signature AUCell score.",
                    "status": "replicated_full",
                },
                "D": {
                    "script": ref("src/panels/fig03/fig03_D.R"),
                    "inputs": [ref("data_small/syn_mye_thin.rds")],
                    "columns_or_pathways": ["umap[,1:2]", "meta$disease (RA, PsA, AS, OA; IA excluded per e1286)"],
                    "statistical_method": "2x3 uniform-square grid (Iron Law 8A coord_fixed ratio=1) with short bottom-right magma bar (Iron Law 8B).",
                    "status": "replicated_full_frozen_scope",
                },
                "E": {
                    "script": ref("src/panels/fig03/fig03_E.R"),
                    "inputs": [ref("data_small/s6_syn_mye_hla_dotplot.tsv"), ref("data_small/s6_pseudobulk_deseq2.tsv")],
                    "columns_or_pathways": ["Exact 10 original MHC genes (HLA-DPB1, HLA-DPA1, HLA-DRB1, HLA-DQA1, HLA-DQB1, HLA-DRA, HLA-C, HLA-B, HLA-A, HLA-E) x 8 SynMye_0..7 subclusters (mean_expr, zscore_expr, pct_exp)"],
                    "statistical_method": "Single-cell 10-gene x 8-subcluster bubble dotplot (area=pct_exp, fill=zscore_expr across 42,634 cells); concordant paired-donor DESeq2 (n=13) logged in runs/fig03_notes.md.",
                    "status": "replicated_full_exact_10_hla_singlecell_dotplot",
                },
                "F": {
                    "script": ref("src/panels/fig03/fig03_F.R"),
                    "inputs": [ref("data_small/s8_syn_mye_gobp_backfill.tsv.gz"), ref("data_small/s8_gobp_backfill_sensitivity.tsv")],
                    "columns_or_pathways": ["GOBP_T_CELL_DIFFERENTIATION_INVOLVED_IN_IMMUNE_RESPONSE (GOBP_T_CELL_DIFF, 42,634 cells, 86/113 genes detected, 0 overlap with CNBP_SIGNATURE)"],
                    "statistical_method": "Single-cell jitter + boxplot across 8 Synovium myeloid subclusters (Kruskal-Wallis P < 2.2e-16; paired-donor n=17 Wilcoxon P = 0.03954, FDR = 0.1785, zero overlap sensitivity).",
                    "status": "replicated_full",
                },
                "G": {
                    "script": ref("src/panels/fig03/fig03_G.R"),
                    "inputs": [
                        ref("data_small/dorothea_viper_nes.rds"),
                        ref("data_small/s9_tf_extended_viper.tsv"),
                        ref("data_small/s8_syn_mye_gobp_backfill.tsv.gz"),
                    ],
                    "columns_or_pathways": [
                        "26 Synovium DoRothEA A-E TFs (incl. MYC, KLF16, ZNF513, HIF1A, STAT2, RELB, NFYB, RARA, SPIB, CREB1)",
                        "Exact signed Spearman rho vs GOBP_ACUTE_INFLAMM (Regulation of acute inflammatory response) & GOBP_T_CELL_DIFF (T cell differentiation involved in immune response)",
                    ],
                    "statistical_method": "Exact signed cluster-mean Spearman correlation rho in [-1, +1] with bidirectional red-white-blue colorbar (ZERO negative-value zero-clamping).",
                    "status": "replicated_full_exact_original_pathways_signed_spearman",
                },
                "H": {
                    "script": ref("src/panels/fig03/fig03_H.R"),
                    "inputs": [
                        ref("data_small/s9_tf_extended_viper.tsv"),
                        ref("data_small/s6_pseudobulk_deseq2.tsv"),
                        ref("runs/panels/fig03/fig03_H_edges.json"),
                    ],
                    "columns_or_pathways": [
                        "s9_tf_extended_viper.tsv (MYC & KLF16 verified in Synovium_Myeloid)",
                        "dorothea::dorothea_hs (A-E, mor>0) x MSigDB GOBP_T_CELL_DIFFERENTIATION_INVOLVED_IN_IMMUNE_RESPONSE x s6_pseudobulk_deseq2.tsv",
                    ],
                    "statistical_method": "100% programmatic direct 6-edge TF->target network binding (MYC -> ENTPD7, BCL3, RARA; KLF16 -> BCL3, RARA, RELB; ZERO shared hub fan-out and ZERO hand-coded edges).",
                    "programmatic_edges": fig03_h_edges,
                    "status": "replicated_full_programmatic_myc_klf16",
                },
            },
            "overlap_sensitivity_audit": [
                ref("data_small/s8_overlap_sensitivity.tsv"),
                ref("data_small/s8_gobp_backfill_sensitivity.tsv"),
            ],
        },
        "fig04": {
            "figure_id": "fig04",
            "original_figure": "Fig. 4 (GSE228972 PsA 2 slides)",
            "compositor": ref("src/figures/compose_fig04.py"),
            "companion_notes": ref("runs/fig04_notes.md"),
            "outputs": {
                "pdf": {**ref("figures/fig04.pdf"), **pdf_meta(root / "figures" / "fig04.pdf")},
                "png": ref("figures/fig04.png"),
                "side_by_side": ref("review/fig04_side_by_side.png"),
                "contact_sheet": ref("review/panels/fig04_contact_sheet.png"),
            },
            "excluded_slots": {
                "SDY2213_RA_4_slides": {
                    "status": "excluded_gated_access",
                    "reason": "RA3A, RA3B, RA6A, RA6B (ImmPort SDY2213) excluded per Gate 1 Option B (login-gated cohort); only public GSE228972 PsA slides GSM7146857 and GSM7146858 are plotted.",
                }
            },
            "panels": {
                "A": {
                    "script": ref("src/panels/fig04/fig04_A.R"),
                    "inputs": [
                        ref("data_small/s13_visium_spots_spatial_ssgsea.tsv.gz"),
                        ref("data_small/st_cell2loc_sce.rds"),
                        ref("runs/visium_orientation_check.json"),
                        ref("data_raw/spatial/GSE228972/GSM7146857_tissue_hires_image.png"),
                        ref("data_raw/spatial/GSE228972/GSM7146857_scalefactors_json.json"),
                        ref("data_raw/spatial/GSE228972/GSM7146858_tissue_hires_image.png"),
                        ref("data_raw/spatial/GSE228972/GSM7146858_scalefactors_json.json"),
                    ],
                    "columns_or_pathways": [
                        "spatial_x, spatial_y, c2l_CNBP_pos_Mac, c2l_Other_Myeloid, expr_CNBP, expr_CD68",
                        "Whole-transcriptome spatial ssGSEA: ssgsea_T_CELL_DIFF, ssgsea_MHC_CLASS_II_REACTOME (2,757 spots)",
                    ],
                    "statistical_method": "2 vertically stacked green-header PsA Visium cards (GSM7146857=1,389 spots, GSM7146858=1,368 spots; coord_fixed ratio=1); Cell2location + H&E hires + CNBP_CD68 side-by-side + REAL bottom split half-violin & boxplot comparisons of ssgsea_T_CELL_DIFF and ssgsea_MHC_CLASS_II_REACTOME (Wilcoxon rank-sum, CNBP+ Mac vs Other myeloid, all P < 2.2e-16).",
                    "status": "replicated_full_psa_2slides_original_ssgsea_endpoints",
                },
                "B": {
                    "script": ref("src/panels/fig04/fig04_B.R"),
                    "inputs": [ref("data_small/s14_spottedpy_ssgsea_distances_raw.tsv")],
                    "columns_or_pathways": [
                        "Strict spot_key (primary_index.1 barcode) 1:1 join (direction=='pathway_to_celltype')",
                        "Exact 3 original axes: c2l_CNBP_pos_Mac_hot, c2l_Myeloid_total_hot, c2l_CNBP_pos_Mac_cold",
                        "Exact 3 original spatial ssGSEA hotspot classes: ssgsea_MHC_CLASS_II_REACTOME_hot, ssgsea_ACUTE_INFLAMMATION_hot, ssgsea_T_CELL_DIFF_hot",
                    ],
                    "surface_and_background_layers": "L2 continuous 784-triangle subdivided barycentric gradient surface (N=28) inside native ggtern simplex blending 400-DPI eyedropper corner stops (top #E8A885, left/right #BCD9A6, bottom wash #EAF5DA) into #FFFFFC center with ggtern::theme_gridsontop() crisp gridlines and black border on top.",
                    "statistical_method": "L2 native ggtern::ggtern() + ggtern::ggplotGrob() on real spot-barcode-aligned Visium spots via dcast(batch+primary_variable+spot_key ~ comparison_variable) and spot-level inverse-distance proximity shares 1/(d+1) (ZERO independent sorting / ZERO quantile zipping).",
                    "status": "replicated_full_psa_2slides_original_ssgsea_endpoints",
                },
                "C": {
                    "script": ref("src/panels/fig04/fig04_C.R"),
                    "inputs": [
                        ref("data_small/s14_spottedpy_ssgsea_distances_raw.tsv"),
                        ref("data_small/s14_spottedpy_ssgsea_summary.tsv"),
                    ],
                    "columns_or_pathways": [
                        "Exact 3 original spatial ssGSEA hotspot endpoints (direction=='celltype_to_pathway'): ssgsea_MHC_CLASS_II_REACTOME_hot, ssgsea_ACUTE_INFLAMMATION_hot, ssgsea_T_CELL_DIFF_hot",
                        "Contrasting c2l_CNBP_pos_Mac_hot vs c2l_CNBP_pos_Mac_cold on GSM7146857 & GSM7146858",
                    ],
                    "statistical_method": "L1 native gghalves::geom_half_violin + median/IQR + two-tailed Wilcoxon rank-sum test on 2 public GSE228972 PsA slides (all 6 contrasts P < 2.2e-16); only login-gated ImmPort SDY2213 4 RA slides remain externally excluded per Gate 1 Option B (Stage 5 scater PCA+k-means spatial permutation concordance preserved in runs/fig04_notes.md).",
                    "status": "replicated_full_psa_2slides_original_ssgsea_endpoints",
                },
            },
            "spatial_permutation_receipt": ref("data_small/st_perm_1000.rds"),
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
