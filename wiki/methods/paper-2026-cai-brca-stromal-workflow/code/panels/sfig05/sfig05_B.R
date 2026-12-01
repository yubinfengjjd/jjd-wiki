# Atomic Panel Script: SFig 5B — 10 Mural subclusters x 30 canonical markers native Seurat::DotPlot [Errata-corrected Mural]
# Native pkg: Seurat::DotPlot (L1)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_mural_display.rds"))
srt@meta.data$paper_disp <- unname(to_paper_label(srt@meta.data$subclusters))

genes_5b <- c(
  "MYL9", "RERGL", "MUSTN1", "FN1", "EGFL6", "IFI27", "MYH11", "GADD45B", "SORBS2",
  "COL3A1", "LUM", "POSTN", "CCL19", "CCL21", "C1S", "CD74", "APOD", "AZGP1",
  "SEPT7", "H3F3A", "SEPT4", "PRKG1", "DLC1", "CCDC102B", "CXCL8", "CXCL3", "CXCL2",
  "CRYAB", "LDLR", "GJA5"
)

p <- build_native_seurat_dotplot(
  srt = srt,
  group_col = "paper_disp",
  group_levels = MURAL_PAPER_ORDER,
  genes = genes_5b,
  y_fs = 8.4, x_fs = 7.4, leg_fs = 8.2,
  dot_scale = 4.8, pct_title = "Percent", exp_title = "Ave Exp"
)

save_panel_outputs(plot_obj = p, fig_id = "sfig05", panel_id = "B", width_in = 6.86, height_in = 4.15)
cat(sprintf("[DONE] sfig05_B (10 Mural x %d markers)\n", sum(genes_5b %in% rownames(srt))))
