# Atomic Panel Script: SFig 4B — 12 EC subclusters x 36+ canonical markers native Seurat::DotPlot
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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_ec_display.rds"))
srt@meta.data$paper_disp <- unname(to_paper_label(srt@meta.data$subclusters))

genes_4b <- c(
  "GJA4", "SEMA3G", "GJA5", "NOTCH4", "NOTCH1", "DLL4", "CD36", "RGCC", "FABP4",
  "ESM1", "VWA1", "PGF", "SELE", "MCTP1", "CNKSR3", "HIF1A", "ACKR1", "CD74",
  "CCL14", "RASAL2", "DOCK4", "MAGI1", "CD24", "KRT19", "AZGP1", "ACTA2", "APOE",
  "COL1A1", "IL6", "CXCL8", "CSF3", "HMOX1", "MT1A", "CYP1A1", "PROX1", "LYVE1", "CCL21"
)

p <- build_native_seurat_dotplot(
  srt = srt,
  group_col = "paper_disp",
  group_levels = EC_PAPER_ORDER,
  genes = genes_4b,
  y_fs = 7.8, x_fs = 6.8, leg_fs = 7.8,
  dot_scale = 4.4, pct_title = "Pct", exp_title = "Exp"
)

save_panel_outputs(plot_obj = p, fig_id = "sfig04", panel_id = "B", width_in = 7.26, height_in = 3.70)
cat(sprintf("[DONE] sfig04_B (12 EC x %d markers)\n", sum(genes_4b %in% rownames(srt))))
