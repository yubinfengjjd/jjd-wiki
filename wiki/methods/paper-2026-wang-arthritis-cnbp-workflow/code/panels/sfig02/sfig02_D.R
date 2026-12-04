#!/usr/bin/env Rscript
# SFig 2D: 2x3 Synovium lineage marker feature UMAPs (IL7R, CD14, MCAM, CD79A, FLT1, PDGFRA) from syn_harmony_thin.rds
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
syh <- readRDS(file.path(root, "data_small", "syn_harmony_thin.rds"))
idx <- subsample_idx(nrow(syh$meta), 65000L, 42L)
genes <- c("IL7R", "CD14", "MCAM", "CD79A", "FLT1", "PDGFRA")
u1 <- syh$umap[idx, 1]; u2 <- syh$umap[idx, 2]
ex <- as.matrix(syh$expr_key[genes, idx, drop = FALSE])
rm(syh); invisible(gc(FALSE))

xr <- range(u1, na.rm = TRUE); yr <- range(u2, na.rm = TRUE)
xc <- mean(xr); yc <- mean(yr); hs <- max(diff(xr), diff(yr)) * 0.54
xl <- c(xc - hs, xc + hs); yl <- c(yc - hs, yc + hs)

make_g <- function(g, show_dr, show_leg) {
  raw_v <- as.numeric(ex[g, ])
  q99 <- quantile(raw_v[raw_v > 0], 0.95, na.rm = TRUE)
  if (!is.finite(q99) || q99 <= 0) q99 <- 1.0
  d <- data.table(UMAP_1 = u1, UMAP_2 = u2, val = pmin(pmax(raw_v / q99, 0), 1))
  setorder(d, val)
  p <- ggplot(d, aes(x = UMAP_1, y = UMAP_2, colour = val)) +
    ggrastr::geom_point_rast(size = 0.14, alpha = 0.80, raster.dpi = 300) +
    scale_colour_gradientn(
      colours = c("#EAEAEA", "#E6B8A8", "#C85A46", "#9E2A1E"),
      limits = c(0, 1), breaks = c(0, 0.25, 0.50, 0.75, 1.00), name = "Expression",
      guide = if (show_leg) guide_colorbar(barwidth = unit(2.5, "mm"), barheight = unit(16, "mm"),
                                           frame.colour = "#222222", frame.linewidth = 0.3) else "none"
    ) +
    coord_fixed(ratio = 1, xlim = xl, ylim = yl, expand = FALSE) +
    labs(title = g, x = if (show_dr) "UMAP1" else NULL, y = if (show_dr) "UMAP2" else NULL)
  if (show_dr) {
    p <- p + tidydr::theme_dr(xlength = 0.28, ylength = 0.28, arrow = grid::arrow(length = unit(0.08, "inches"), type = "closed")) +
      theme(axis.title = element_text(family = JTM_FONT, face = "bold", size = 7.8))
  } else {
    p <- p + theme_void(base_family = JTM_FONT)
  }
  p + theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.4, hjust = 0.5, margin = margin(b = 1)),
    legend.position = if (show_leg) "left" else "none",
    legend.title = element_text(family = JTM_FONT, face = "bold", size = 7.4),
    legend.text  = element_text(family = JTM_FONT, face = "bold", size = 7.0),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(2, 2, 2, 2)
  )
}

p_hdr <- ggplot() +
  annotate("text", x = 0.5, y = 0.5, label = "Synovium", family = JTM_FONT, fontface = "bold", size = 3.2, colour = "#111111") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) + theme_void()

g1 <- make_g("IL7R", FALSE, TRUE); g2 <- make_g("CD14", FALSE, FALSE); g3 <- make_g("MCAM", FALSE, FALSE)
g4 <- make_g("CD79A", TRUE, FALSE); g5 <- make_g("FLT1", FALSE, FALSE); g6 <- make_g("PDGFRA", FALSE, FALSE)
p_all <- p_hdr / ((g1 | g2 | g3) / (g4 | g5 | g6)) + plot_layout(heights = c(0.08, 0.92)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig02", "D", width_in = 5.10, height_in = 4.10)
