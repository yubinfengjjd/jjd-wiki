#!/usr/bin/env Rscript
# SFig 12B: Synovium T/NK 1x3 feature UMAP strip (CD3E, NCAM1, CD4) in crimson ramp
# CD8A absent from 11,530-gene 8-cohort intersection -> honestly displays CD3E alongside NCAM1 & CD4.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
  library(patchwork)
})

root <- resolve_paper_root()
df <- fread(file.path(root, "data_small", "s_wave2to4_syn_tnk_contract.tsv.gz"), select = c("UMAP_1", "UMAP_2", "CD3E", "NCAM1", "CD4"))
df <- df[is.finite(UMAP_1) & is.finite(UMAP_2)]

make_feat <- function(gene, show_axes = FALSE, show_bar = FALSE) {
  d <- df[, .(UMAP_1, UMAP_2, val = pmin(pmax(as.numeric(get(gene)), 0), 2.5))]
  setorder(d, val)
  p <- ggplot(d, aes(x = UMAP_1, y = UMAP_2, colour = val)) +
    ggrastr::geom_point_rast(size = 0.20, alpha = 0.85, raster.dpi = 300) +
    scale_colour_gradientn(
      colours = c("#F4F2F0", "#DFB2AE", "#BD5952", "#8E161B"),
      limits = c(0, 2.5), breaks = c(0, 0.5, 1.0, 1.5, 2.0, 2.5), name = NULL,
      guide = if (show_bar) guide_colorbar(barwidth = unit(2.4, "mm"), barheight = unit(20, "mm")) else "none"
    ) +
    labs(title = gene, x = if (show_axes) "UMAP1" else NULL, y = if (show_axes) "UMAP2" else NULL)
  if (show_axes) {
    p <- p + tidydr::theme_dr(xlength = 0.24, ylength = 0.24, arrow = grid::arrow(length = unit(1.8, "mm"), type = "closed"))
  } else {
    p <- p + theme_void(base_family = JTM_FONT)
  }
  p + theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    axis.title = element_text(size = 7.2, face = "bold"),
    legend.position = if (show_bar) "right" else "none",
    legend.text = element_text(size = 7.0, face = "bold"),
    panel.grid = element_blank(),
    plot.margin = margin(2, 2, 2, 2)
  )
}

p_all <- (make_feat("CD3E", TRUE, FALSE) | make_feat("NCAM1", FALSE, TRUE) | make_feat("CD4", FALSE, FALSE)) +
  plot_layout(widths = c(1, 1.15, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig12", "B", width_in = 4.65, height_in = 2.95)
