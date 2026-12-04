#!/usr/bin/env Rscript
# SFig 6B: 2x3 Synovium myeloid marker feature UMAPs (CD14, C1QB, CD163, CNBP, SPP1; FCGR3A/S100B/BATF3 absent from 8-cohort intersection)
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
sym <- readRDS(file.path(root, "data_small", "syn_mye_thin.rds"))
ct  <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
             select = c("cell", "UMAP_1", "UMAP_2", "C1QB", "CD163", "CNBP", "SPP1"))
cd14_v <- as.numeric(sym$expr_key["CD14", match(ct$cell, colnames(sym$expr_key))])
ct[, CD14 := ifelse(is.finite(cd14_v), cd14_v, 0)]
rm(sym); invisible(gc(FALSE))

xr <- range(ct$UMAP_1, na.rm = TRUE); yr <- range(ct$UMAP_2, na.rm = TRUE)
xc <- mean(xr); yc <- mean(yr); hs <- max(diff(xr), diff(yr)) * 0.54
xl <- c(xc - hs, xc + hs); yl <- c(yc - hs, yc + hs)
vmax <- 3.0

make_g <- function(g, show_dr) {
  d <- ct[, .(UMAP_1, UMAP_2, val = pmin(pmax(get(g), 0), vmax))]
  setorder(d, val)
  p <- ggplot(d, aes(x = UMAP_1, y = UMAP_2, colour = val)) +
    ggrastr::geom_point_rast(size = 0.16, alpha = 0.85, raster.dpi = 300) +
    scale_colour_gradientn(colours = c("#EEF2E6", "#C3E09B", "#7BC143", "#4B8F29"),
                           limits = c(0, vmax), guide = "none") +
    coord_fixed(ratio = 1, xlim = xl, ylim = yl, expand = FALSE) +
    labs(title = g, x = if (show_dr) "UMAP1" else NULL, y = if (show_dr) "UMAP2" else NULL)
  if (show_dr) {
    p <- p + tidydr::theme_dr(xlength = 0.28, ylength = 0.28, arrow = grid::arrow(length = unit(0.08, "inches"), type = "closed")) +
      theme(axis.title = element_text(family = JTM_FONT, face = "bold", size = 7.8))
  } else {
    p <- p + theme_void(base_family = JTM_FONT)
  }
  p + theme(
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.6, hjust = 0.5, margin = margin(b = 1)),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(2, 2, 2, 2)
  )
}

# Bottom-right shared colorbar tile matching SFig 6B
bar_df <- data.frame(x = 1, y = seq(0, vmax, length.out = 100))
p_leg <- ggplot(bar_df, aes(x = x, y = y, fill = y)) +
  geom_tile(width = 0.14) +
  scale_fill_gradientn(colours = c("#EEF2E6", "#C3E09B", "#7BC143", "#4B8F29"), guide = "none") +
  annotate("text", x = 1.02, y = vmax * 1.15, label = "Expression", family = JTM_FONT, fontface = "bold", size = 2.8) +
  annotate("text", x = 1.12, y = c(0, 1, 2, 3), label = c("0.0", "1.0", "2.0", "3.0"),
           hjust = 0, family = JTM_FONT, fontface = "bold", size = 2.5) +
  coord_cartesian(xlim = c(0.65, 1.85), ylim = c(-0.2, vmax * 1.28), expand = FALSE) +
  theme_void()

p_all <- ((make_g("CD14", FALSE) | make_g("C1QB", FALSE) | make_g("CD163", FALSE)) /
          (make_g("CNBP", TRUE)  | make_g("SPP1", FALSE) | p_leg)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig06", "B", width_in = 8.25, height_in = 3.70)
