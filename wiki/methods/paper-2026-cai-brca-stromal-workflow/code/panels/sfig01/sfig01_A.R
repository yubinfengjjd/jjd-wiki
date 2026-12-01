# Atomic Panel Script: SFig 1A — All-stromal joint UMAP colored by GSE_number (Harmony integration)
# Native pkg: Seurat + ggplot2 + tidydr (L2)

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
emb <- read.delim(file.path(PAPER_ROOT, "runs", "fig01_joint_umap.tsv"), check.names = FALSE)
rownames(emb) <- emb$cell_id
emb <- emb[intersect(rownames(emb), colnames(srt)), , drop = FALSE]
emb$GSE_number <- as.character(srt@meta.data[rownames(emb), "GSE_number"])
present_gse <- intersect(names(PAL_GSE), unique(emb$GSE_number))
emb$GSE_number <- factor(emb$GSE_number, levels = present_gse)

xr <- range(emb$UMAP_1, na.rm = TRUE)
yr <- range(emb$UMAP_2, na.rm = TRUE)

p <- ggplot(emb, aes(UMAP_1, UMAP_2, colour = GSE_number)) +
  geom_point(size = 1.25, alpha = 0.85, stroke = 0) +
  scale_colour_manual(values = PAL_GSE[present_gse], name = "GSE_number:", drop = FALSE) +
  theme_void(base_size = 10.0) +
  theme(
    legend.position = "right",
    legend.title = element_text(size = 9.8, colour = "#111111"),
    legend.text = element_text(size = 9.0, colour = "#111111"),
    legend.key.height = unit(0.36, "cm"),
    plot.margin = margin(8, 6, 10, 10)
  ) +
  guides(colour = guide_legend(override.aes = list(size = 3.6, alpha = 1)))

p <- add_corner_l_axes(p, xr, yr, xlab = "UMAP_1", ylab = "UMAP_2",
                       frac = 0.22, text_size = 2.9, lwd = 0.65)

save_panel_outputs(plot_obj = p, fig_id = "sfig01", panel_id = "A", width_in = 6.15, height_in = 4.92)
cat(sprintf("[DONE] sfig01_A (n=%d, datasets=%d)\n", nrow(emb), length(present_gse)))
