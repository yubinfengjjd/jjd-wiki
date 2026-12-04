#!/usr/bin/env Rscript
# SFig 11D: PB T/NK 1x3 feature UMAP strip (CD8A, CD4, NCAM1) in coral-terracotta ramp
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
  library(ggrastr)
  library(tidydr)
  library(patchwork)
})

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_tnk_thin.rds"))
u1 <- as.numeric(pb$umap[, 1]); u2 <- as.numeric(pb$umap[, 2])
ek <- pb$expr_key

make_feat <- function(gene, show_axes = FALSE, show_bar = FALSE) {
  x <- as.numeric(ek[gene, ])
  df <- data.table(UMAP_1 = u1, UMAP_2 = u2, val = pmin(x, 2.5))[is.finite(UMAP_1) & is.finite(UMAP_2)]
  setorder(df, val)
  p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = val)) +
    ggrastr::geom_point_rast(size = 0.14, alpha = 0.85, raster.dpi = 300) +
    scale_colour_gradientn(
      colours = c("#F2F2F2", "#ECC5B4", "#DC8968", "#BD492A"),
      limits = c(0, 2.5), breaks = c(0, 0.5, 1.0, 1.5, 2.0, 2.5), name = NULL,
      guide = if (show_bar) guide_colorbar(direction = "horizontal", barwidth = unit(38, "mm"), barheight = unit(2.6, "mm")) else "none"
    ) +
    labs(title = gene, x = if (show_axes) "UMAP1" else NULL, y = if (show_axes) "UMAP2" else NULL)
  if (show_axes) {
    p <- p + tidydr::theme_dr(xlength = 0.25, ylength = 0.25, arrow = grid::arrow(length = unit(1.8, "mm"), type = "closed"))
  } else {
    p <- p + theme_void(base_family = JTM_FONT)
  }
  p + theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    axis.title = element_text(size = 7.2, face = "bold"),
    legend.position = if (show_bar) "bottom" else "none",
    legend.text = element_text(size = 7.0, face = "bold"),
    panel.grid = element_blank(),
    plot.margin = margin(2, 2, 2, 2)
  )
}

p_all <- (make_feat("CD8A", TRUE, FALSE) | make_feat("CD4", FALSE, TRUE) | make_feat("NCAM1", FALSE, FALSE)) +
  plot_layout(widths = c(1, 1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig11", "D", width_in = 4.45, height_in = 2.40)
