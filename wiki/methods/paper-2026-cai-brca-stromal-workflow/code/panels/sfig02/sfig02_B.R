# Atomic Panel Script: SFig 2B — 14 Fib subclusters x canonical markers native Seurat::DotPlot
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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_caf_display.rds"))
srt@meta.data$paper_disp <- unname(to_paper_label(srt@meta.data$subclusters))

genes_2b <- c(
  "ACTA2", "TAGLN", "MYL9", "HAS1", "BAG3", "HSPA6", "CLEC3B", "PLA2G2A", "PI16", "CD248",
  "RORA", "BNC2", "KCND2", "PRKG1", "CXCL8", "CXCL3", "CXCL1", "CXCL2", "NFKB1", "ZSWIM6",
  "APOD", "APOE", "ITM2A", "PTGDS", "CCL19", "CXCL10", "CXCL9", "COL12A1", "COL10A1", "SULF1",
  "ABCA8", "SVEP1", "ABCA10", "ENO1", "TGFBI", "CA9", "PGK1", "CD74", "HLA-DRA", "HLA-DRB1",
  "LUM", "SFRP2", "CCN5", "NOTCH3", "F2R", "A2M"
)

p <- build_native_seurat_dotplot(
  srt = srt,
  group_col = "paper_disp",
  group_levels = FIB_PAPER_ORDER,
  genes = genes_2b,
  y_fs = 7.4, x_fs = 6.2, leg_fs = 7.6,
  dot_scale = 3.8, pct_title = "Percent", exp_title = "Ave Exp"
)

save_panel_outputs(plot_obj = p, fig_id = "sfig02", panel_id = "B", width_in = 7.10, height_in = 3.85)
cat(sprintf("[DONE] sfig02_B (14 Fib x %d markers)\n", sum(genes_2b %in% rownames(srt))))
