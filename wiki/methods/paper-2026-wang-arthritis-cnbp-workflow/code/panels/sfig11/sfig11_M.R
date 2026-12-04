#!/usr/bin/env Rscript
# SFig 11M: Side-by-side PB Myeloid CD86 UMAP & PB T/NK CD28 UMAP in cool-to-crimson ramp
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
pbm <- readRDS(file.path(root, "data_small", "pb_mye_thin.rds"))
pbt <- readRDS(file.path(root, "data_small", "pb_tnk_thin.rds"))

make_um <- function(obj, gene, title_txt) {
  x <- as.numeric(obj$expr_key[gene, ])
  cap <- max(quantile(x[x > 0], 0.98, na.rm = TRUE), 1.5)
  df <- data.table(UMAP_1 = as.numeric(obj$umap[, 1]), UMAP_2 = as.numeric(obj$umap[, 2]), val = pmin(x, cap))
  df <- df[is.finite(UMAP_1) & is.finite(UMAP_2)]
  setorder(df, val)
  ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = val)) +
    ggrastr::geom_point_rast(size = 0.20, alpha = 0.85, raster.dpi = 300) +
    scale_colour_gradientn(
      colours = c("#8DC4D8", "#C8DCE6", "#EE9B82", "#DC382C"),
      limits = c(0, cap), breaks = pretty_breaks(n = 4), name = NULL,
      guide = guide_colorbar(barwidth = unit(2.5, "mm"), barheight = unit(22, "mm"))
    ) +
    labs(title = title_txt, x = "UMAP1", y = "UMAP2") +
    tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(1.8, "mm"), type = "closed")) +
    theme(
      text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
      plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      axis.title = element_text(size = 7.4, face = "bold"),
      legend.position = "right",
      legend.text = element_text(size = 7.0, face = "bold"),
      panel.grid = element_blank(),
      plot.margin = margin(3, 3, 3, 3)
    )
}

p_all <- (make_um(pbm, "CD86", "CD86 (PB Myeloid)") | make_um(pbt, "CD28", "CD28 (PB T/NK)")) +
  plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig11", "M", width_in = 4.30, height_in = 3.10)
