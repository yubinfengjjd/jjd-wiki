# Atomic Panel Script: SFig 1B — Major stromal lineage canonical markers native Seurat::DotPlot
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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_all_stromal_display.rds"))
srt@meta.data$major_disp <- unname(dplyr::recode(
  as.character(srt@meta.data$lineage),
  "Fib" = "Fib", "EC" = "EC", "Mural" = "Mural cell"
))

genes_1b <- c("COL1A1", "COL1A2", "DCN", "PECAM1", "VWF", "CD34", "ACTA2", "PDGFRB", "MCAM")
p <- build_native_seurat_dotplot(
  srt = srt,
  group_col = "major_disp",
  group_levels = c("Fib", "EC", "Mural cell"),
  genes = genes_1b,
  y_fs = 10.0, x_fs = 9.6, leg_fs = 9.4,
  dot_scale = 7.2, pct_title = "Percent", exp_title = "Ave Exp"
)

save_panel_outputs(plot_obj = p, fig_id = "sfig01", panel_id = "B", width_in = 5.66, height_in = 4.92)
cat(sprintf("[DONE] sfig01_B (3 lineages x %d markers)\n", sum(genes_1b %in% rownames(srt))))
