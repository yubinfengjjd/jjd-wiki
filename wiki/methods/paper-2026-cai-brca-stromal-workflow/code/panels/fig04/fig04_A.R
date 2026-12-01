# Atomic Panel Script: Fig 4A — Normal vs Tumor split EC UMAP (fastMNNUMAP2D)
# Native pkg: Seurat + ggplot2 (L2); Wiki ref: split-condition-umap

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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_ec_display.rds"))
p <- build_split_condition_umap(
  srt = srt, reduction = "fastMNNUMAP2D",
  pal = PAL_EC, cluster_order = EC_PAPER_ORDER,
  legend_ncol = 2, show_l_axes = FALSE,
  pt_size = 0.36, title_size = 10.2, legend_size = 7.8
)
save_panel_outputs(plot_obj = p, fig_id = "fig04", panel_id = "A", width_in = 4.25, height_in = 3.80)
cat("[DONE] fig04_A\n")
