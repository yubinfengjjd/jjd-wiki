# Atomic Panel Script: SFig 2A — Fib HarmonyUMAP2D by GSE_number + Tissue Ratio + Patient % Fib boxplot/jitter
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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_caf_display.rds"))
p <- build_gse_umap_plus_prop_panel(
  srt = srt,
  reduction = "HarmonyUMAP2D",
  axis_prefix = "HarmonyUMAP2D",
  cluster_order = FIB_PAPER_ORDER,
  prop_tsv = file.path(PAPER_ROOT, "data_small", "tables", "caf_patient_proportions.tsv"),
  stats_tsv = file.path(PAPER_ROOT, "data_small", "tables", "caf_patient_prop_stats.tsv"),
  x_prop_label = "% Fib cells in sample",
  normal_label = "ANT",
  pt_size = 0.85, y_fs = 6.6, leg_fs = 6.6
)

save_panel_outputs(plot_obj = p, fig_id = "sfig02", panel_id = "A", width_in = 4.72, height_in = 3.85)
cat("[DONE] sfig02_A\n")
