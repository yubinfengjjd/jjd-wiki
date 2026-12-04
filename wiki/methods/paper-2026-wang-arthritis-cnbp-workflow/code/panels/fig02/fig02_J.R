#!/usr/bin/env Rscript
# Fig 2J: CSRNP1 expression feature UMAP in PB Myeloid with tidydr L-arrows & slim top-right brick-red colorbar
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
pbm <- readRDS(file.path(root, "data_small", "pb_mye_thin.rds"))
df <- data.frame(
  UMAP1 = pbm$umap[, 1],
  UMAP2 = pbm$umap[, 2],
  expr  = as.numeric(pbm$expr_key["CSRNP1", ])
)
rm(pbm); invisible(gc(FALSE))
# Sort low-to-high so expressing cells sit cleanly on top
df <- df[order(df$expr), ]
cap_hi <- max(4, ceiling(quantile(df$expr, 0.998)))

p <- ggplot(df, aes(x = UMAP1, y = UMAP2, colour = pmin(expr, cap_hi))) +
  ggrastr::geom_point_rast(size = 0.25, alpha = 0.90, raster.dpi = 300) +
  scale_colour_gradientn(
    colours = c("#EAEAEA", "#E6B8A8", "#C85A46", "#9E2A1E"),
    limits = c(0, cap_hi),
    breaks = pretty_breaks(n = 4),
    name = "Expression",
    guide = guide_colorbar(
      barwidth = unit(3.0, "mm"),
      barheight = unit(17, "mm"),
      ticks.colour = "#111111",
      frame.colour = "#333333",
      frame.linewidth = 0.4,
      title.position = "top"
    )
  ) +
  square_pad_coord(df$UMAP1, df$UMAP2, pad_mult = 1.08) +
  labs(title = "CSRNP1", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = unit(0.10, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 10, hjust = 0.5, margin = margin(b = 1)),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 9, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = "right",
    legend.title = element_text(family = JTM_FONT, face = "bold", size = 8.2),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.0),
    legend.margin = margin(0, 2, 0, -4),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 4, 4, 10)
  )

save_panel_pdf_png(p, "fig02", "J", width_in = 3.00, height_in = 2.00)
