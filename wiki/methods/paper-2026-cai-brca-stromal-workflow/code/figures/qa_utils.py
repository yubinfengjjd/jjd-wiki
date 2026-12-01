"""
Lossless 1.000000 pure-translation PyMuPDF compositor, 600-DPI PNG renderer,
400-DPI original-vs-replicated side-by-side generator, common-scale [ORIG Crop | REPLICATED]
panel contact sheet builder, and exact per-panel real-input SHA-256 provenance writer.
Enforces Iron Laws 2, 4, 6, 7.
"""
import os, sys, json, math, hashlib, re, yaml
import pymupdf
from PIL import Image, ImageDraw, ImageFont

# Exact normalized (x0, y0, x1, y1) panel crop boxes on original reference images
ORIG_PANEL_CROPS = {
    "fig01": {
        "B": (0.00, 0.29, 0.39, 0.58),
        "C": (0.39, 0.29, 1.00, 0.58),
        "D": (0.00, 0.58, 1.00, 1.00),
    },
    "fig02": {
        "A": (0.00, 0.00, 0.28, 0.24),
        "B": (0.28, 0.00, 0.57, 0.24),
        "C": (0.57, 0.00, 1.00, 0.24),
        "D": (0.00, 0.24, 0.72, 0.45),
        "E": (0.72, 0.24, 1.00, 0.45),
        "F": (0.00, 0.45, 0.26, 0.67),
        "G": (0.26, 0.45, 0.53, 0.67),
        "H": (0.53, 0.45, 0.77, 0.67),
        "I": (0.77, 0.45, 1.00, 0.67),
        "J": (0.00, 0.67, 0.56, 1.00),
        "K": (0.56, 0.67, 1.00, 1.00),
    },
    "fig03": {
        "A": (0.00, 0.00, 0.51, 0.26),
        "B": (0.51, 0.00, 1.00, 0.46),
        "C": (0.00, 0.26, 0.51, 0.46),
        "D": (0.00, 0.46, 0.50, 0.72),
        "E": (0.50, 0.46, 1.00, 0.72),
    },
    "fig04": {
        "A": (0.00, 0.00, 0.35, 0.23),
        "B": (0.35, 0.00, 0.63, 0.23),
        "C": (0.63, 0.00, 1.00, 0.23),
        "D": (0.00, 0.23, 0.75, 0.42),
        "E": (0.75, 0.23, 1.00, 0.42),
        "F": (0.00, 0.42, 0.44, 0.60),
        "G": (0.44, 0.42, 0.72, 0.60),
        "H": (0.72, 0.42, 1.00, 0.60),
        "I": (0.00, 0.60, 0.57, 0.79),
        "J": (0.00, 0.79, 0.57, 1.00),
        "K": (0.57, 0.60, 1.00, 1.00),
    },
    "fig05": {
        "A": (0.00, 0.00, 0.36, 0.23),
        "B": (0.36, 0.00, 0.65, 0.23),
        "C": (0.65, 0.00, 1.00, 0.23),
        "D": (0.00, 0.23, 0.74, 0.42),
        "E": (0.74, 0.23, 1.00, 0.42),
        "F": (0.00, 0.42, 0.45, 0.572),
        "G": (0.45, 0.42, 0.73, 0.572),
        "H": (0.73, 0.42, 1.00, 0.572),
        "I": (0.00, 0.572, 0.31, 1.00),
        "J": (0.31, 0.572, 0.562, 1.00),
        "K": (0.562, 0.572, 1.00, 1.00),
    },
    "fig06": {
        "A": (0.00, 0.00, 0.34, 0.35),
        "B": (0.34, 0.00, 1.00, 0.35),
        "C": (0.00, 0.35, 0.362, 0.782),
        "D": (0.365, 0.35, 1.00, 0.603),
        "E": (0.365, 0.603, 1.00, 0.860),
        "F": (0.00, 0.782, 0.362, 1.00),
        "G": (0.365, 0.860, 0.82, 1.00),
        "H": (0.82, 0.860, 1.00, 1.00),
    },
    "sfig01": {
        "A": (0.00, 0.00, 0.536, 1.00),
        "B": (0.518, 0.00, 1.00, 1.00),
    },
    "sfig02": {
        "A": (0.00, 0.00, 0.359, 0.322),
        "B": (0.359, 0.00, 1.00, 0.320),
        "C": (0.00, 0.302, 0.440, 0.610),
        "D": (0.45, 0.32, 1.00, 1.00),
        "E": (0.00, 0.61, 0.45, 1.00),
    },
    "sfig03": {
        "A": (0.00, 0.00, 1.00, 0.65),
        "B": (0.00, 0.65, 1.00, 1.00),
    },
    "sfig04": {
        "A": (0.00, 0.00, 0.34, 0.37),
        "B": (0.34, 0.00, 1.00, 0.37),
        "C": (0.00, 0.37, 0.308, 0.78),
        "D": (0.308, 0.37, 1.00, 1.00),
    },
    "sfig05": {
        "A": (0.00, 0.00, 0.44, 0.27),
        "B": (0.44, 0.00, 1.00, 0.27),
        "C": (0.00, 0.270, 1.00, 0.745),
        "D": (0.355, 0.614, 1.00, 1.00),
    },
    "sfig06": {
        "A": (0.00, 0.00, 1.00, 0.43),
        "B": (0.00, 0.43, 0.56, 0.71),
        "C": (0.00, 0.71, 0.56, 1.00),
        "D": (0.56, 0.43, 1.00, 1.00),
    },
}

# Exact white-out masks (normalized full-image coords x0, y0, x1, y1) for interlocking L-shaped original panels
ORIG_PANEL_MASKS = {
    "sfig01": {
        "A": [(0.518, 0.000, 0.536, 0.300)],
        "B": [(0.518, 0.440, 0.538, 0.620)],
    },
    "sfig02": {
        "A": [(0.165, 0.300, 0.359, 0.322)],
        "C": [(0.000, 0.302, 0.170, 0.324)],
    },
    "sfig05": {
        "C": [(0.355, 0.616, 1.000, 0.745)],
        "D": [(0.355, 0.614, 0.605, 0.630), (0.810, 0.614, 1.000, 0.634)],
    },
}

# Exact authoritative input files read by each panel script (audited line-by-line against src/panels/*)
PANEL_EXACT_INPUTS = {
    "fig01": {
        "B": (["data_small/objects/seurat_all_stromal_display.rds"], "3,000 stratified stromal cells; joint PCA+UMAP (2,000 HVG, dims=1:15, seed=42) grouped by lineage (Mural cell/EC/Fib)"),
        "C": (["data_small/objects/seurat_all_stromal_display.rds", "runs/fig01_joint_umap.tsv"], "3,000 stromal cells on shared fig01_B joint UMAP; 9 canonical markers via scCustomize::FeaturePlot_scCustom(order=TRUE)"),
        "D": (["data_small/objects/seurat_caf_display.rds", "data_small/objects/seurat_ec_display.rds", "data_small/objects/seurat_mural_display.rds"], "3 lineage display UMAPs (Fib 14 HarmonyUMAP2D, EC 12 fastMNNUMAP2D, Mural 10 HarmonyUMAP2D) with supergroup hulls"),
    },
    "fig02": {
        "A": (["data_small/objects/seurat_caf_display.rds"], "2,500 CAF display cells on HarmonyUMAP2D split by Tissue (Normal vs Tumor)"),
        "B": (["data_small/objects/seurat_caf_display.rds"], "2,500 CAF cells; 4 AddModuleScore programs (lpCAF, mCAF, tCAF, ifnCAF) clipped to [q02, q98]"),
        "C": (["data_small/tables/tcga_brca_multivar_cox_36clusters.tsv", "data_small/tables/moesm5_inhouse_cox_official.tsv", "data_small/tables/caf_roe_subtype.tsv", "data_small/tables/caf_roe_tissue.tsv", "data_small/tables/cox_rmst_5yr_ph_violated.tsv"], "TCGA 01A complete-case stratified Cox (n=804, events=113, EPV=18.83; C3/C8/C12 PH-violated grey NA) + MOESM5 inhouse + full 114,225-cell Subtype(5)/Tissue(3) Ro/e"),
        "D": (["data_small/tables/caf_functional_genes_zscore.tsv"], "47 functional genes (Chemokines/MHC-I/MHC-II) x 14 Fib subclusters Z-score clamped [-1, 1]"),
        "E": (["data_small/tables/caf_progeny_top500.tsv"], "PROGENy top=500 14 pathways x 14 Fib subclusters row Z-score clamped [-2, 2]"),
        "F": (["data_small/tables/caf_diffusionmap.tsv", "data_small/tables/caf_monocle3_pseudotime.tsv"], "2,500 100%-matched CAF cells in DC1_embedded/DC2_embedded + 12-bin monotone monocle3 pseudotime dashed trajectory legs"),
        "G": (["data_small/tables/caf_sctour_trajectory.tsv"], "2,500 CAF cells in native scTour latent_1/latent_2 space with binned vf_1/vf_2 velocity arrows & sctour_ptime"),
        "H": (["data_small/objects/monocle3_cds_caf.rds"], "Native monocle3 CDS UMAP colored by pseudotime (q99 scaled, PiYG)"),
        "I": (["data_small/objects/seurat_caf_display.rds"], "2,500 CAF cells in destiny DC1/DC2 colored by dominant standardized module score (mCAF/ifnCAF/tCAF/lpCAF)"),
        "J": (["data_small/tables/fig2j_fib_signature_means.tsv", "data_small/objects/visium_rctd/seurat_visium_CAA.rds", "data_small/objects/visium_rctd/seurat_visium_LND.rds"], "2 slices (CAA, LND) x 14 Fib raw marker signature mean expression (NOT RCTD), [q02, q98] visual scaling"),
        "K": (["data_small/objects/cellchat_fib_malig.rds"], "Native CellChat v2 full CellChatDB.human (3,233 pairs); Fib -> Malignant 10 COLLAGEN LR pairs (thresh=0.05)"),
    },
    "fig03": {
        "A": (["data_small/tables/tcga_brca_bayesprism_fractions.tsv"], "TCGA-BRCA 01A (n=1,081) BayesPrism fractions; full symmetric Spearman correlation matrix via corrplot(type='full', order='hclust', addrect=5)"),
        "B": (["data_small/objects/visium_rctd/seurat_visium_LNA.rds", "data_small/objects/visium_rctd/seurat_visium_LNC.rds", "data_small/objects/visium_rctd/seurat_visium_GSM6433593.rds", "data_small/objects/visium_rctd/seurat_visium_GSM6433599.rds"], "4x4 Visium RCTD full-mode weights (2 high ABCA8: LNA/LNC; 2 low ABCA8 distinct patients: GSM6433593[P14]/GSM6433599[P2]); per-tile q99 contrast"),
        "C": (["data_small/tables/fig3c_primary_sample_groups.tsv", "data_small/tables/fig3c_checkpoint_primary.tsv", "runs/fig3c_primary_group_receipt.json"], "100% same-source TCGA 01A (n=1,081: 540 high vs 541 low) 8-checkpoint-excluded BayesPrism split (lpFib_group_no8) + *_log2cpm1; live-asserted Wilcoxon+BH Q diff <1e-12"),
        "D": (["data_small/tables/fig3d_checkpoint_lr_expr_pct.tsv"], "12 checkpoint ligands on C10_lpFib_ABCA8 vs 9 receptors pooled across CD8+/CD4+ T cells; Average Expression (color) & Percent Expressed (size)"),
        "E": (["data_small/objects/visium_rctd/seurat_visium_LNC.rds", "data_small/tables/fig3e_joint_top25_spots.tsv"], "Slice LNC H&E + 468/4,729 (9.90%) joint top-25% (w>=q75) C10_lpFib_ABCA8 & Exhausted_T spots + 2x2 Spatial log-expr (LGALS3 [LGALS9 probe absent], HAVCR2, CD86, CTLA4; 0.98 non-zero quantile cap)"),
    },
    "fig04": {
        "A": (["data_small/objects/seurat_ec_display.rds"], "2,400 EC display cells on fastMNNUMAP2D split by Tissue (Normal vs Tumor)"),
        "B": (["data_small/objects/seurat_ec_display.rds"], "2,400 EC cells on fastMNNUMAP2D; 4 canonical markers (SEMA3G, ACKR1, RGCC, LYVE1; 0.98 non-zero quantile cap)"),
        "C": (["data_small/tables/tcga_brca_multivar_cox_36clusters.tsv", "data_small/tables/moesm5_inhouse_cox_official.tsv", "data_small/tables/endo_roe_subtype.tsv", "data_small/tables/endo_roe_tissue.tsv"], "TCGA 01A stratified Cox (n=804, EPV=18.83; stars=nominal P<0.05, BH Q>0.05) + MOESM5 inhouse + full 83,477-cell Subtype(5)/Tissue(3) Ro/e"),
        "D": (["data_small/objects/seurat_ec_unbiased.rds"], "Unbiased EC Seurat mean expression across 5 functional gene blocks (VEGF/Notch/Chemokines/MHC/Guidance), column Z-score clamped [-1, 1]"),
        "E": (["data_small/tables/endo_progeny_top500.tsv"], "PROGENy top=500 14 pathways x 12 EC subclusters row Z-score clamped [-2, 2]"),
        "F": (["data_small/objects/seurat_ec_unbiased.rds", "data_small/tables/endo_monocle3_pseudotime.tsv"], "1,799 finite-pseudotime unbiased blood-vascular ECs (C1-C9; 1 Inf-pt cell dropped at line 23) destiny::DiffusionMap(fastMNN, k=30) + stats::loess(span=0.85) monocle3 pseudotime curve (5th-95th pct, 30 pts, root=Y_18)"),
        "G": (["data_small/objects/monocle3_cds_ec.rds"], "Native monocle3 CDS EC UMAP colored by pseudotime (q99 scaled, PiYG)"),
        "H": (["data_small/objects/seurat_ec_unbiased.rds", "runs/fig04_ec_bv_diffusion.tsv"], "1,799 finite-pseudotime unbiased blood-vascular ECs on exact 4F DC1/DC2 colored by Stalk_like_Score (red) vs Tip_like_Score (blue)"),
        "I": (["data_small/tables/fig4i_cpdb_ec_stromal_counts.tsv"], "Official CellPhoneDB v5.0.0 12 EC x 36 Stromal interaction count matrix + top/right total interaction x10^3 barplots"),
        "J": (["data_small/tables/fig4j_ec_spatial_6slices.tsv"], "3x6 (18 tiles) spatial RCTD weights (C4_TipEC_PGF, C5_VenEC_HIF1A, C9_emtEC_COL1A1 across CAA/CAB/CAC/LNA/LNC/LND; per-tile q99)"),
        "K": (["data_small/tables/endo_metabolism_aucell_limma.tsv"], "scMetabolism(AUCell) + one-vs-rest limma BH<0.05 top metabolic pathways (-Log P value vs logFC)"),
    },
    "fig05": {
        "A": (["data_small/objects/seurat_mural_display.rds"], "2,000 Mural display cells on HarmonyUMAP2D split by Tissue (Normal vs Tumor)"),
        "B": (["data_small/objects/seurat_mural_display.rds"], "2,000 Mural cells; Angiogenic_Score, Quiescent_Score, ACTA2, RGS5 via FeaturePlot_scCustom"),
        "C": (["data_small/tables/tcga_brca_multivar_cox_36clusters.tsv", "data_small/tables/moesm5_inhouse_cox_official.tsv", "data_small/tables/pvl_roe_subtype.tsv", "data_small/tables/pvl_roe_tissue.tsv"], "TCGA 01A stratified Cox (n=804, EPV=18.83; C4_tPC_SEPT7 star=nominal P=0.0395, BH Q=0.395) + MOESM5 inhouse + full 35,816-cell Subtype(5)/Tissue(3) Ro/e"),
        "D": (["data_small/objects/seurat_mural_unbiased.rds"], "Unbiased Mural Seurat mean expression across Chemokines & MHC blocks, column Z-score clamped [-1, 1]"),
        "E": (["data_small/tables/pvl_progeny_top500.tsv"], "PROGENy top=500 14 pathways x 10 Mural subclusters row Z-score clamped [-2, 2]"),
        "F": (["data_small/tables/pvl_diffusionmap.tsv", "data_small/tables/pvl_monocle3_pseudotime.tsv"], "2,000 100%-matched Mural cells in DC1_embedded/DC2_embedded + two subcluster-grouped stats::loess(span=0.85) monocle3 (root=Y_3) bifurcation trajectories (4th-96th pct, 25 pts/branch, +/-0.036*dy offset)"),
        "G": (["data_small/objects/monocle3_cds_mural.rds"], "Native monocle3 CDS Mural UMAP colored by pseudotime (q99 scaled, PiYG)"),
        "H": (["data_small/objects/seurat_mural_display.rds"], "2,000 Mural cells in destiny DC1/DC2 colored by Angiogenic_Score (red) vs Quiescent_Score (blue)"),
        "I": (["data_small/tables/pvl_fig5i_gam_curves.tsv"], "8-gene dynamic pseudotime curves fitted by pre-locked mgcv::gam(expr ~ s(pseudotime, bs='cs')) along monocle3 trunk"),
        "J": (["data_small/objects/cellchat_mural_ec.rds"], "Native CellChat v2 full CellChatDB.human; C1_tPC_COL3A1 & C2_SMC_FN1 -> C4_TipEC_PGF 13 LR pairs (thresh=0.05)"),
        "K": (["data_small/tables/pvl_metabolism_aucell_limma.tsv"], "scMetabolism(AUCell) + one-vs-rest limma BH<0.05 top Mural metabolic pathways (-Log P value vs logFC)"),
    },
    "fig06": {
        "A": (["data_small/objects/seurat_tme_stromal_merged.rds"], "9,300 conflict-free merged Stromal(36) + GSE176078 TME cells; recomputed RunUMAP(pca, dims=1:20, seed=42)"),
        "B": (["data_small/tables/fig6b_cpdb_tme_stromal_counts.tsv"], "Official CellPhoneDB v5.0.0 TME x 36 Stromal (Fib|EC|Mural cell) interaction counts + top/right barplots"),
        "C": (["data_small/objects/cellchat_tme_all.rds"], "Native CellChat v2 full CellChatDB.human (1,865 metacells); C8_iFib_CCL19 -> TME 8 LR pairs (thresh=0.05)"),
        "D": (["data_small/objects/visium_rctd/seurat_visium_LNA.rds"], "Surrogate TLS Slice 1 (LNA, z4=1.846) 2x4 spatial RCTD + gene expr; GC.B marked NA (reference_label_missing)"),
        "E": (["data_small/objects/visium_rctd/seurat_visium_CAA.rds"], "Surrogate TLS Slice 2 (CAA, z4=1.421) 2x4 spatial RCTD + gene expr; GC.B marked NA (reference_label_missing)"),
        "F": (["data_small/objects/cellchat_tme_all.rds"], "Native CellChat v2 full CellChatDB.human; C4_TipEC_PGF -> Macrophage/Monocyte 5 LR pairs (thresh=0.05)"),
        "G": (["data_small/objects/visium_rctd/seurat_visium_LNA.rds"], "Slice LNA 1x3 spatial RCTD weights (C4_TipEC_PGF, Macrophage, M2_LAM1_FABP5; per-tile q99)"),
        "H": (["data_small/objects/visium_rctd/seurat_visium_LNA.rds"], "Slice LNA dual-color Spatial log-expr co-expression of CCL14 (red) & CCR1 (blue), 0.98 non-zero quantile cap"),
    },
    "sfig01": {
        "A": (["data_small/objects/seurat_all_stromal_display.rds", "runs/fig01_joint_umap.tsv"], "3,000 stratified stromal cells on shared joint PCA+UMAP (runs/fig01_joint_umap.tsv; axes UMAP_1/UMAP_2) colored by 9 present GSE_number datasets"),
        "B": (["data_small/objects/seurat_all_stromal_display.rds"], "Native Seurat::DotPlot of 3 major lineages (Fib, EC, Mural cell) x 9 canonical markers (COL1A1..MCAM)"),
    },
    "sfig02": {
        "A": (["data_small/objects/seurat_caf_display.rds", "data_small/tables/caf_patient_proportions.tsv", "data_small/tables/caf_patient_prop_stats.tsv"], "Fib HarmonyUMAP2D colored by GSE_number + tissue Ratio stacked bar (ANT/T/LM) + patient-level % Fib boxplot/jitter with same-source patient-clustered perm-KW BH stars"),
        "B": (["data_small/objects/seurat_caf_display.rds"], "Native Seurat::DotPlot of 14 Fib subclusters x 46 canonical subcluster markers"),
        "C": (["data_small/objects/seurat_caf_display.rds"], "Fib HarmonyUMAP2D colored by Angiogenic score (AddModuleScore, [q02, q98])"),
        "D": (["data_small/tables/caf_kegg_ora.tsv"], "14 Fib subcluster KEGG ORA bubble matrix (clusterProfiler::enrichKEGG on MOESM3 DEGs; size=Count, color=-log10(p.adjust))"),
        "E": (["data_small/tables/caf_metabolism_aucell_limma.tsv"], "Fib scMetabolism(AUCell) + one-vs-rest limma BH<0.05 top 12 metabolic pathways lollipop dotchart"),
    },
    "sfig03": {
        "A": (["data_small/objects/visium_inhouse/CAA.rds", "data_small/objects/visium_inhouse/CAB.rds", "data_small/objects/visium_inhouse/CAC.rds", "data_small/objects/visium_inhouse/CAD.rds", "data_small/objects/visium_inhouse/LNA.rds", "data_small/objects/visium_inhouse/LNB.rds", "data_small/objects/visium_inhouse/LNC.rds", "data_small/objects/visium_inhouse/LND.rds"], "All 8 in-house Visium slices read from intact visium_inhouse/{CAA..CAD,LNA..LND}.rds (LNB 4,454 spots; bypassing corrupted visium_rctd/seurat_visium_LNB.rds) x 3 Fib markers (COL1A1, COL1A2, DCN) 24-tile framed spatial expression grid"),
        "B": (["data_small/objects/visium_rctd/seurat_visium_GSM6433621.rds", "data_small/objects/visium_rctd/seurat_visium_GSM6433623.rds", "data_small/objects/visium_rctd/seurat_visium_GSM6433589.rds", "data_small/objects/visium_rctd/seurat_visium_GSM6433616.rds"], "4 distinct-patient public GSE210616 example slices (P21/P22/P12/P18: GSM6433621, GSM6433623, GSM6433589, GSM6433616) central 11%-90% H&E tissue core raster + C10_lpFib_ABCA8 & CD8_Cytotoxic_T RCTD full-mode spatial maps"),
    },
    "sfig04": {
        "A": (["data_small/objects/seurat_ec_display.rds", "data_small/tables/endo_patient_proportions.tsv", "data_small/tables/endo_patient_prop_stats.tsv"], "EC fastMNNUMAP2D colored by GSE_number + tissue Ratio stacked bar (ANT/T/LM) + patient-level % EC boxplot/jitter with same-source patient-clustered perm-KW BH stars"),
        "B": (["data_small/objects/seurat_ec_display.rds"], "Native Seurat::DotPlot of 12 EC subclusters x 37 canonical EC markers"),
        "C": (["data_small/objects/seurat_ec_display.rds"], "EC fastMNNUMAP2D colored by Angiogenic_Score (AddModuleScore, [q02, q98])"),
        "D": (["data_small/tables/endo_kegg_ora.tsv"], "12 EC subcluster faceted horizontal KEGG ORA barplots (-log10(p.adjust) with right-hand gene counts)"),
    },
    "sfig05": {
        "A": (["data_small/objects/seurat_mural_display.rds", "data_small/tables/pvl_patient_proportions.tsv", "data_small/tables/pvl_patient_prop_stats.tsv"], "Mural HarmonyUMAP2D colored by GSE_number + tissue Ratio stacked bar (N/T/LM) + patient-level % Mural boxplot/jitter with same-source patient-clustered perm-KW BH stars [errata-corrected Mural]"),
        "B": (["data_small/objects/seurat_mural_display.rds"], "Native Seurat::DotPlot of 10 Mural subclusters x 30 canonical Mural markers [errata-corrected Mural]"),
        "C": (["data_small/tables/pvl_kegg_ora.tsv"], "10 Mural subcluster faceted horizontal KEGG ORA barplots (-log10(p.adjust) with right-hand gene counts) [errata-corrected Mural]"),
        "D": (["data_small/objects/cellchat_tme_all.rds", "data_small/tables/sfig5d_vegfa_network_audit.tsv"], "Native CellChat v2 full-DB (3,233 pairs) VEGF/VEGFA directed circle network across 49 Stromal+TME nodes: top 220/350 non-self VEGFA edges (out of 355 total directed pairs; 5 VEGFA autocrine self-loops unplotted and disclosed) with fan-spread staggered-tier receiver-rim arrowheads, symmetric reciprocal edge separation, and zero-collision radial labels"),
    },
    "sfig06": {
        "A": (["data_small/objects/visium_rctd/seurat_visium_LNA.rds", "data_small/objects/visium_rctd/seurat_visium_LNC.rds", "data_small/objects/visium_rctd/seurat_visium_CAA.rds"], "3 Visium slices (LNA, LNC, CAA) x 9 plotted RCTD cell types (C8_iFib_CCL19, C4_TipEC_PGF, Macrophage, M2_LAM1_FABP5, CD4_Effector_T, Exhausted_T, CD8_Cytotoxic_T, Treg, IFIT1_T) 27-tile RCTD grid"),
        "B": (["data_small/objects/visium_inhouse/CAA.rds", "data_small/objects/visium_inhouse/CAB.rds", "data_small/objects/visium_inhouse/CAC.rds", "data_small/objects/visium_inhouse/CAD.rds", "data_small/objects/visium_inhouse/LNA.rds", "data_small/objects/visium_inhouse/LNB.rds", "data_small/objects/visium_inhouse/LNC.rds", "data_small/objects/visium_inhouse/LND.rds"], "All 8 in-house Visium slices read from intact visium_inhouse/{CAA..CAD,LNA..LND}.rds (LNB 4,454 spots; bypassing corrupted visium_rctd/seurat_visium_LNB.rds) dual-color spatial co-expression of CCL19 (blue) & CCR7 (red) mapped to unified cross-slice positive q98 absolute scales (dominant normalized gene per spot)"),
        "C": (["data_small/objects/visium_inhouse/CAA.rds", "data_small/objects/visium_inhouse/CAB.rds", "data_small/objects/visium_inhouse/CAC.rds", "data_small/objects/visium_inhouse/CAD.rds", "data_small/objects/visium_inhouse/LNA.rds", "data_small/objects/visium_inhouse/LNB.rds", "data_small/objects/visium_inhouse/LNC.rds", "data_small/objects/visium_inhouse/LND.rds"], "All 8 in-house Visium slices read from intact visium_inhouse/{CAA..CAD,LNA..LND}.rds (LNB 4,454 spots; bypassing corrupted visium_rctd/seurat_visium_LNB.rds) 4-color TLS overlay (CD8A, CD79A, CD19, CD3E) mapped to unified cross-slice positive q98 absolute scales (dominant normalized gene per spot)"),
        "D": (["data_small/objects/cellchat_tme_all.rds"], "Native CellChat v2 full-DB (3,233 pairs) C4_TipEC_PGF -> TME bubble plot (PRGn shape=21, plotmath vector superscripts CD8+/CD4+; errata-corrected C4_TipEC_PGF sender)"),
    },
}

def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def load_spec(paper_root):
    spec_path = os.path.join(paper_root, "src", "figures", "panel_spec.yaml")
    with open(spec_path, "r", encoding="utf-8") as f:
        return yaml.safe_load(f)

def _build_contact_sheets(paper_root, fig_id, fcfg, im_orig_full):
    """Build equal-physical-scale [ORIG crop | REPLICATED 1:1 panel] contact sheets."""
    W_in = float(fcfg["canvas_w_in"])
    H_in = float(fcfg["canvas_h_in"])
    panels_dir = os.path.join(paper_root, "runs", "panels", fig_id)
    rev_panels = os.path.join(paper_root, "review", "panels")
    os.makedirs(rev_panels, exist_ok=True)

    panel_ids = list(fcfg["panels"].keys())
    sheet_paths = []
    per_sheet = 4
    n_sheets = math.ceil(len(panel_ids) / per_sheet)
    try:
        fnt_hdr = ImageFont.truetype("arialbd.ttf", 24)
        fnt_sub = ImageFont.truetype("arial.ttf", 18)
    except Exception:
        fnt_hdr = fnt_sub = ImageFont.load_default()

    orig_ppi_x = (im_orig_full.width / W_in) if im_orig_full is not None else 300.0
    orig_ppi_y = (im_orig_full.height / H_in) if im_orig_full is not None else 300.0
    orig_ppi = 0.5 * (orig_ppi_x + orig_ppi_y)

    for si in range(n_sheets):
        chunk = panel_ids[si * per_sheet : (si + 1) * per_sheet]
        cols = 2 if len(chunk) > 1 else 1
        rows = math.ceil(len(chunk) / cols)
        half_w, cell_h = 740, 760
        pair_gap = 14
        cell_w = 2 * half_w + pair_gap + 24
        hdr_h = 70
        pad = 26
        sheet = Image.new("RGB",
                          (cols * cell_w + (cols + 1) * pad, rows * (cell_h + hdr_h) + (rows + 1) * pad),
                          (240, 240, 240))
        draw = ImageDraw.Draw(sheet)

        for idx, pid in enumerate(chunk):
            pcfg = fcfg["panels"][pid]
            pw_in = float(pcfg["width_in"])
            ph_in = float(pcfg["height_in"])
            r, c = divmod(idx, cols)
            x = pad + c * (cell_w + pad)
            y = pad + r * (cell_h + hdr_h + pad)
            draw.rectangle([x, y, x + cell_w, y + hdr_h + cell_h], fill=(255, 255, 255), outline=(170, 170, 170), width=2)

            crop = None
            if im_orig_full is not None and pid in ORIG_PANEL_CROPS.get(fig_id, {}):
                fx0, fy0, fx1, fy1 = ORIG_PANEL_CROPS[fig_id][pid]
                ow, oh = im_orig_full.size
                cx0, cy0, cx1, cy1 = int(round(fx0 * ow)), int(round(fy0 * oh)), int(round(fx1 * ow)), int(round(fy1 * oh))
                crop = im_orig_full.crop((cx0, cy0, cx1, cy1)).copy()
                # Apply white-out masks for interlocking L-shaped original panels to prevent neighbor bleed
                masks = ORIG_PANEL_MASKS.get(fig_id, {}).get(pid, [])
                if masks:
                    cdraw = ImageDraw.Draw(crop)
                    for mx0, my0, mx1, my1 in masks:
                        lx0 = max(0, int(round(mx0 * ow)) - cx0)
                        ly0 = max(0, int(round(my0 * oh)) - cy0)
                        lx1 = min(crop.width, int(round(mx1 * ow)) - cx0)
                        ly1 = min(crop.height, int(round(my1 * oh)) - cy0)
                        if lx1 > lx0 and ly1 > ly0:
                            cdraw.rectangle([lx0, ly0, lx1, ly1], fill=(255, 255, 255))

            p_png = os.path.join(panels_dir, f"{fig_id}_{pid}.png")
            im_r = Image.open(p_png).convert("RGB") if os.path.exists(p_png) else None

            # Compute STRICT common physical display scale (px per print inch) shared by ORIG & REP
            rep_ppi = (im_r.width / pw_in) if im_r is not None else 300.0
            max_phys_w = pw_in
            max_phys_h = ph_in
            if crop is not None:
                max_phys_w = max(max_phys_w, crop.width / orig_ppi)
                max_phys_h = max(max_phys_h, crop.height / orig_ppi)
            common_ppi = min((half_w - 10) / max(max_phys_w, 1e-6), (cell_h - 16) / max(max_phys_h, 1e-6))

            draw.text((x + 12, y + 6),
                      f"{fig_id} Panel {pid} ({pw_in}x{ph_in} in · common display scale {common_ppi:.0f} px/in)",
                      fill=(17, 17, 17), font=fnt_hdr)
            draw.text((x + 12, y + 38), f"ORIG crop ({common_ppi:.0f} px/in)", fill=(80, 80, 80), font=fnt_sub)
            draw.text((x + 12 + half_w + pair_gap, y + 38), f"REPLICATED 1:1 ({common_ppi:.0f} px/in)", fill=(15, 75, 140), font=fnt_sub)

            mid_x = x + 12 + half_w + pair_gap // 2
            draw.line([(mid_x, y + hdr_h + 6), (mid_x, y + hdr_h + cell_h - 6)], fill=(210, 210, 210), width=2)

            if crop is not None:
                ow2 = max(1, int(round((crop.width / orig_ppi) * common_ppi)))
                oh2 = max(1, int(round((crop.height / orig_ppi) * common_ppi)))
                im_o2 = crop.resize((ow2, oh2), Image.Resampling.LANCZOS)
                ox = x + 12 + (half_w - im_o2.width) // 2
                oy = y + hdr_h + (cell_h - im_o2.height) // 2
                sheet.paste(im_o2, (ox, oy))

            if im_r is not None:
                rw2 = max(1, int(round((im_r.width / rep_ppi) * common_ppi)))
                rh2 = max(1, int(round((im_r.height / rep_ppi) * common_ppi)))
                im_r2 = im_r.resize((rw2, rh2), Image.Resampling.LANCZOS)
                rx = x + 12 + half_w + pair_gap + (half_w - im_r2.width) // 2
                ry = y + hdr_h + (cell_h - im_r2.height) // 2
                sheet.paste(im_r2, (rx, ry))

        sp = os.path.join(rev_panels, f"{fig_id}_contact_sheet.png" if n_sheets == 1 else f"{fig_id}_contact_sheet_{si+1}.png")
        sheet.save(sp)
        sheet_paths.append(sp)
        if si == 0 and n_sheets > 1:
            sheet.save(os.path.join(rev_panels, f"{fig_id}_contact_sheet.png"))

    return sheet_paths

def _collect_provenance(paper_root, fig_id, fcfg, scales_map=None):
    panels_dir = os.path.join(paper_root, "runs", "panels", fig_id)
    provenance = []
    for pid, pcfg in fcfg["panels"].items():
        panel_pdf = os.path.join(panels_dir, f"{fig_id}_{pid}.pdf")
        if not os.path.exists(panel_pdf):
            raise FileNotFoundError(f"Missing atomic panel PDF: {panel_pdf}")
        in_paths, metric_desc = PANEL_EXACT_INPUTS[fig_id][pid]
        input_records = []
        for ip in in_paths:
            abs_ip = os.path.join(paper_root, ip)
            if not os.path.exists(abs_ip):
                raise FileNotFoundError(f"Missing input file declared for {fig_id}_{pid}: {abs_ip}")
            input_records.append({"path": ip, "sha256": sha256_file(abs_ip)})
        sx, sy = (scales_map[pid] if scales_map and pid in scales_map else (1.0, 1.0))
        provenance.append({
            "panel": pid,
            "script": pcfg["script"],
            "script_sha256": sha256_file(os.path.join(paper_root, pcfg["script"])),
            "pdf": f"runs/panels/{fig_id}/{fig_id}_{pid}.pdf",
            "svg": f"runs/panels/{fig_id}/{fig_id}_{pid}.svg",
            "png": f"runs/panels/{fig_id}/{fig_id}_{pid}.png",
            "native_pkg": pcfg["native_pkg"],
            "native_fn": pcfg["native_fn"],
            "native_level": pcfg["native_level"],
            "input_files": input_records,
            "grouping_and_metric": metric_desc,
            "notes_file": fcfg["notes_file"],
            "wiki_template_ref": pcfg["wiki_template_ref"],
            "sha256_pdf": sha256_file(panel_pdf),
            "scale_x": round(sx, 6),
            "scale_y": round(sy, 6),
        })
    return provenance

def refresh_contact_sheets_and_source(paper_root, fig_id, dpi_full=600):
    """Regenerate ONLY contact sheets and runs/<fig_id>_source.json without modifying frozen runs/<fig_id>.{pdf,png}."""
    spec = load_spec(paper_root)
    fcfg = spec["figures"][fig_id]
    W_in = float(fcfg["canvas_w_in"])
    H_in = float(fcfg["canvas_h_in"])
    out_pdf = os.path.join(paper_root, "runs", f"{fig_id}.pdf")
    out_png = os.path.join(paper_root, "runs", f"{fig_id}.png")
    if not (os.path.exists(out_pdf) and os.path.exists(out_png)):
        raise FileNotFoundError(f"Frozen figure missing: {out_pdf} or {out_png}")

    orig_path = os.path.join(paper_root, fcfg["orig_ref"])
    im_orig_full = Image.open(orig_path).convert("RGB") if os.path.exists(orig_path) else None
    sheet_paths = _build_contact_sheets(paper_root, fig_id, fcfg, im_orig_full)

    # Preserve existing scale_x/scale_y if present
    rec_path = os.path.join(paper_root, "runs", f"{fig_id}_source.json")
    scales_map = {}
    if os.path.exists(rec_path):
        with open(rec_path, "r", encoding="utf-8") as f:
            old = json.load(f)
        for p in old.get("panels", []):
            scales_map[p["panel"]] = (p.get("scale_x", 1.0), p.get("scale_y", 1.0))

    provenance = _collect_provenance(paper_root, fig_id, fcfg, scales_map)
    rec = {
        "fig_id": fig_id,
        "canvas_w_in": W_in,
        "canvas_h_in": H_in,
        "export_dpi": dpi_full,
        "excluded_panels": fcfg.get("excluded", []),
        "notes_file": fcfg["notes_file"],
        "notes_sha256": sha256_file(os.path.join(paper_root, fcfg["notes_file"])),
        "pdf": f"runs/{fig_id}.pdf",
        "png": f"runs/{fig_id}.png",
        "sha256_pdf": sha256_file(out_pdf),
        "sha256_png": sha256_file(out_png),
        "side_by_side": f"review/{fig_id}_side_by_side.png",
        "contact_sheets": [os.path.relpath(p, paper_root).replace("\\", "/") for p in sheet_paths],
        "contact_sheet_mode": "common_physical_scale_orig_crop_vs_replicated_panel",
        "panels": provenance,
    }
    with open(rec_path, "w", encoding="utf-8") as f:
        json.dump(rec, f, indent=2, ensure_ascii=False)
    print(f"[REFRESH-META OK] {fig_id}: frozen PDF/PNG untouched ({rec['sha256_pdf'][:12]}), {len(sheet_paths)} common-scale contact sheet(s) & source updated")
    return rec

def compose_figure(paper_root, fig_id, dpi_full=600):
    spec = load_spec(paper_root)
    fcfg = spec["figures"][fig_id]
    W_in = float(fcfg["canvas_w_in"])
    H_in = float(fcfg["canvas_h_in"])
    W_pt, H_pt = W_in * 72.0, H_in * 72.0

    doc = pymupdf.open()
    page = doc.new_page(width=W_pt, height=H_pt)
    page.draw_rect(pymupdf.Rect(0, 0, W_pt, H_pt), color=None, fill=(1, 1, 1))

    panels_dir = os.path.join(paper_root, "runs", "panels", fig_id)
    scales_map = {}

    for pid, pcfg in fcfg["panels"].items():
        panel_pdf = os.path.join(panels_dir, f"{fig_id}_{pid}.pdf")
        if not os.path.exists(panel_pdf):
            raise FileNotFoundError(f"Missing atomic panel PDF: {panel_pdf}")

        src = pymupdf.open(panel_pdf)
        spage = src[0]
        sw, sh = spage.rect.width, spage.rect.height
        exp_w = float(pcfg["width_in"]) * 72.0
        exp_h = float(pcfg["height_in"]) * 72.0
        if abs(sw - exp_w) > 1.2 or abs(sh - exp_h) > 1.2:
            raise ValueError(
                f"Iron Law 2 VIOLATION on {fig_id}_{pid}: panel PDF is {sw:.2f}x{sh:.2f}pt "
                f"vs spec {exp_w:.2f}x{exp_h:.2f}pt (>1.2pt mismatch)"
            )

        x0 = float(pcfg["x_in"]) * 72.0
        y0 = float(pcfg["y_in"]) * 72.0
        target = pymupdf.Rect(x0, y0, x0 + sw, y0 + sh)
        scales_map[pid] = (target.width / sw, target.height / sh)
        page.show_pdf_page(target, src, 0, keep_proportion=True, overlay=True)
        src.close()

        lx, ly = pcfg.get("label_pos", [pcfg["x_in"], pcfg["y_in"] + 0.14])
        letter_pt = round(12.5 * (W_in / 7.2), 1)
        page.insert_text(
            pymupdf.Point(float(lx) * 72.0, float(ly) * 72.0),
            pid,
            fontname="hebo",
            fontsize=letter_pt,
            color=(0.067, 0.067, 0.067),
        )

    out_pdf = os.path.join(paper_root, "runs", f"{fig_id}.pdf")
    out_png = os.path.join(paper_root, "runs", f"{fig_id}.png")
    doc.save(out_pdf, garbage=4, deflate=True)
    pix = doc[0].get_pixmap(dpi=dpi_full, alpha=False)
    pix.save(out_png)
    doc.close()

    rev_dir = os.path.join(paper_root, "review")
    os.makedirs(rev_dir, exist_ok=True)

    orig_path = os.path.join(paper_root, fcfg["orig_ref"])
    sbs_path = os.path.join(rev_dir, f"{fig_id}_side_by_side.png")
    im_orig_full = Image.open(orig_path).convert("RGB") if os.path.exists(orig_path) else None

    if im_orig_full is not None:
        im_rep = Image.open(out_png).convert("RGB")
        target_h = 2200
        def resize_h(im, h):
            w = max(1, int(round(im.width * (h / im.height))))
            return im.resize((w, h), Image.Resampling.LANCZOS)
        im_o = resize_h(im_orig_full, target_h)
        im_r = resize_h(im_rep, target_h)
        pad = 40; hdr = 60
        canvas = Image.new("RGB", (im_o.width + im_r.width + 3 * pad, target_h + hdr + pad), (248, 248, 248))
        canvas.paste(im_o, (pad, hdr))
        canvas.paste(im_r, (2 * pad + im_o.width, hdr))
        draw = ImageDraw.Draw(canvas)
        try:
            fnt = ImageFont.truetype("arialbd.ttf", 34)
        except Exception:
            fnt = ImageFont.load_default()
        draw.text((pad, 12), f"ORIGINAL ({fig_id})", fill=(20, 20, 20), font=fnt)
        draw.text((2 * pad + im_o.width, 12), f"REPLICATED ({fig_id}, 1:1 pure-translation vector)", fill=(15, 75, 140), font=fnt)
        canvas.save(sbs_path)

    sheet_paths = _build_contact_sheets(paper_root, fig_id, fcfg, im_orig_full)
    provenance = _collect_provenance(paper_root, fig_id, fcfg, scales_map)

    rec = {
        "fig_id": fig_id,
        "canvas_w_in": W_in,
        "canvas_h_in": H_in,
        "export_dpi": dpi_full,
        "excluded_panels": fcfg.get("excluded", []),
        "notes_file": fcfg["notes_file"],
        "notes_sha256": sha256_file(os.path.join(paper_root, fcfg["notes_file"])),
        "pdf": f"runs/{fig_id}.pdf",
        "png": f"runs/{fig_id}.png",
        "sha256_pdf": sha256_file(out_pdf),
        "sha256_png": sha256_file(out_png),
        "side_by_side": f"review/{fig_id}_side_by_side.png",
        "contact_sheets": [os.path.relpath(p, paper_root).replace("\\", "/") for p in sheet_paths],
        "contact_sheet_mode": "common_physical_scale_orig_crop_vs_replicated_panel",
        "panels": provenance,
    }
    rec_path = os.path.join(paper_root, "runs", f"{fig_id}_source.json")
    with open(rec_path, "w", encoding="utf-8") as f:
        json.dump(rec, f, indent=2, ensure_ascii=False)

    print(f"[OK] {fig_id}: {W_in}x{H_in} in ({pix.width}x{pix.height} px @ {dpi_full} DPI), {len(provenance)} panels @ 1.000000 scale, {len(sheet_paths)} common-scale contact sheet(s)")
    return rec

def rebuild_unified_source(paper_root):
    all_figs = {}
    total_panels = 0
    order = ["fig01", "fig02", "fig03", "fig04", "fig05", "fig06",
             "sfig01", "sfig02", "sfig03", "sfig04", "sfig05", "sfig06"]
    for fid in order:
        p = os.path.join(paper_root, "runs", f"{fid}_source.json")
        if os.path.exists(p):
            with open(p, "r", encoding="utf-8") as f:
                rec = json.load(f)
            all_figs[fid] = rec
            total_panels += len(rec.get("panels", []))
    master = {
        "paper": "2026-cai-brca-stromal",
        "doi": "10.1038/s41698-026-01718-1",
        "stage": "Stage 6 Wave 1+2 (Main Fig 1-6 + Supplementary Fig 1-6)",
        "total_figures": len(all_figs),
        "total_computational_panels": total_panels,
        "excluded_non_computational_panels": ["fig01_A", "fig03_F", "fig03_G", "fig03_H"],
        "figures": all_figs,
    }
    p_runs = os.path.join(paper_root, "runs", "source.json")
    p_root = os.path.join(paper_root, "source.json")
    txt = json.dumps(master, indent=2, ensure_ascii=False)
    for out in (p_runs, p_root):
        with open(out, "w", encoding="utf-8") as f:
            f.write(txt)
    print(f"[OK] Unified source.json written ({len(all_figs)} figs, {total_panels} panels, sha256={sha256_file(p_runs)[:12]})")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: qa_utils.py [--refresh-meta] <fig_id> [paper_root]")
        sys.exit(2)
    if sys.argv[1] == "--refresh-meta":
        fig_id = sys.argv[2]
        root = sys.argv[3] if len(sys.argv) > 3 else os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
        refresh_contact_sheets_and_source(root, fig_id)
        rebuild_unified_source(root)
    elif sys.argv[1] == "--rebuild-source":
        root = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
        rebuild_unified_source(root)
    else:
        fig_id = sys.argv[1]
        root = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
        compose_figure(root, fig_id)
        rebuild_unified_source(root)
