#!/usr/bin/env Rscript
# SFig 2F: Stacked PB myeloid S100A8 & FCGR3A feature UMAPs (BATF3 absent from frozen pb_mye_thin.rds expr_key, disclosed in notes)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(patchwork)
})

root <- resolve_paper_root()
pbm <- readRDS(file.path(root, "data_small", "pb_mye_thin.rds"))
u1 <- pbm$umap[, 1]; u2 <- pbm$umap[, 2]
ex <- as.matrix(pbm$expr_key[c("S100A8", "FCGR3A"), , drop = FALSE])
rm(pbm); invisible(gc(FALSE))

xr <- range(u1, na.rm = TRUE); yr <- range(u2, na.rm = TRUE)
xc <- mean(xr); yc <- mean(yr); hs <- max(diff(xr), diff(yr)) * 0.54
xl <- c(xc - hs, xc + hs); yl <- c(yc - hs, yc + hs)

make_f <- function(g) {
  v <- as.numeric(ex[g, ])
  q99 <- max(quantile(v, 0.99, na.rm = TRUE), 1.0)
  d <- data.table(UMAP_1 = u1, UMAP_2 = u2, val = pmin(pmax(v, 0), q99))
  setorder(d, val)
  ggplot(d, aes(x = UMAP_1, y = UMAP_2, colour = val)) +
    ggrastr::geom_point_rast(size = 0.18, alpha = 0.85, raster.dpi = 300) +
    scale_colour_gradientn(
      colours = c("#EDF2F8", "#A7C4E2", "#5A89BF", "#2B568E"),
      limits = c(0, q99), breaks = pretty_breaks(n = 4), name = "Expression",
      guide = guide_colorbar(barwidth = unit(2.6, "mm"), barheight = unit(16, "mm"),
                             frame.colour = "#222222", frame.linewidth = 0.3)
    ) +
    coord_fixed(ratio = 1, xlim = xl, ylim = yl, expand = FALSE) +
    labs(title = g) +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.6, hjust = 0.5, margin = margin(b = 1)),
      legend.position = "right",
      legend.title = element_text(family = JTM_FONT, face = "bold", size = 7.4),
      legend.text  = element_text(family = JTM_FONT, face = "bold", size = 7.0),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(4, 4, 4, 6)
    )
}

p_all <- (make_f("S100A8") / make_f("FCGR3A")) + plot_layout(heights = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig02", "F", width_in = 3.05, height_in = 4.10)
