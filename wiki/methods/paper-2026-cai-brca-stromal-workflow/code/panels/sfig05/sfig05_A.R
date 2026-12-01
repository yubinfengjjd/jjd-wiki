# Atomic Panel Script: SFig 5A — Mural HarmonyUMAP2D by GSE_number + Tissue Ratio + Patient % Mural [Errata-corrected Mural]
# Native pkg: Seurat + ggplot2 + cowplot (L2)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(cowplot)
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_mural_display.rds"))
p <- build_gse_umap_plus_prop_panel(
  srt = srt,
  reduction = "HarmonyUMAP2D",
  axis_prefix = "HarmonyUMAP2D",
  cluster_order = MURAL_PAPER_ORDER,
  prop_tsv = file.path(PAPER_ROOT, "data_small", "tables", "pvl_patient_proportions.tsv"),
  stats_tsv = file.path(PAPER_ROOT, "data_small", "tables", "pvl_patient_prop_stats.tsv"),
  x_prop_label = "% Mural cells in sample",
  normal_label = "N",
  pt_size = 0.85, y_fs = 7.0, leg_fs = 6.8
)

save_panel_outputs(plot_obj = p, fig_id = "sfig05", panel_id = "A", width_in = 4.95, height_in = 4.15)
cat("[DONE] sfig05_A (Errata-corrected Mural)\n")
