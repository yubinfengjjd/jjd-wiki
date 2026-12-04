#!/usr/bin/env Rscript
# Fig 1G: Synovium major-lineage UMAP (frozen lineages, tidydr::theme_dr short L arrows)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
syn <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))
idx <- subsample_idx(nrow(syn$meta), max_n = 110000L, seed = 42L)
cl_present <- intersect(c("B", "Endothelial", "Myeloid", "Stromal", "T/NK", "Other"), unique(as.character(syn$meta$cluster)))
df <- data.frame(
  UMAP1   = syn$umap[idx, 1],
  UMAP2   = syn$umap[idx, 2],
  cluster = factor(syn$meta$cluster[idx], levels = cl_present)
)
rm(syn); invisible(gc(FALSE))

p <- ggplot(df, aes(x = UMAP1, y = UMAP2, colour = cluster)) +
  ggrastr::geom_point_rast(size = 0.22, alpha = 0.85, raster.dpi = 300) +
  scale_colour_manual(values = PAL_SYN_MAJOR[cl_present], name = NULL) +
  guides(colour = guide_legend(override.aes = list(size = 3.8, alpha = 1))) +
  square_pad_coord(df$UMAP1, df$UMAP2, pad_mult = 1.08) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = unit(0.11, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 10, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = c(0.18, 0.86),
    legend.background = element_blank(),
    legend.key = element_blank(),
    legend.key.height = unit(4.0, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 10, colour = "#111111"),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 6, 6, 12)
  )

save_panel_pdf_png(p, "fig01", "G", width_in = 3.55, height_in = 3.20)
