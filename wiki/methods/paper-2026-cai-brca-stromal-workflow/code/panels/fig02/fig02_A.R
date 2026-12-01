# Atomic Panel Script: Fig 2A — Normal vs Tumor split Fibroblast UMAP
# Native pkg: Seurat + tidydr (L2); Wiki ref: split-condition-umap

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
p <- build_split_condition_umap(
  srt = srt, reduction = "HarmonyUMAP2D",
  pal = PAL_FIB, cluster_order = FIB_PAPER_ORDER,
  legend_ncol = 2, show_l_axes = TRUE, axis_prefix = "UMAP2D",
  pt_size = 0.36, title_size = 10.2, legend_size = 7.4
)
save_panel_outputs(plot_obj = p, fig_id = "fig02", panel_id = "A", width_in = 3.45, height_in = 3.85)
cat("[DONE] fig02_A\n")
