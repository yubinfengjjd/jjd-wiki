#!/usr/bin/env Rscript
# Fig 2A: PB Myeloid 12-subcluster UMAP with numeric centroid labels + tidydr L-arrows + right dot legend
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(ggrastr)
  library(tidydr)
  library(ggrepel)
})

root <- resolve_paper_root()
pbm <- readRDS(file.path(root, "data_small", "pb_mye_thin.rds"))
df <- data.frame(
  UMAP1 = pbm$umap[, 1],
  UMAP2 = pbm$umap[, 2],
  subcluster = factor(as.character(pbm$meta$subcluster), levels = PB_MYE_LEVELS)
)
rm(pbm); invisible(gc(FALSE))

# Cluster centroids for numeric index stamps (0..11)
cent <- aggregate(cbind(UMAP1, UMAP2) ~ subcluster, df, median)
cent$num <- sub("^PBMye_", "", as.character(cent$subcluster))

lbl_expr <- make_sup_expr_vec(PB_MYE_LABELS[PB_MYE_LEVELS], bold_face = TRUE)
names(lbl_expr) <- PB_MYE_LEVELS

p <- ggplot(df, aes(x = UMAP1, y = UMAP2, colour = subcluster)) +
  ggrastr::geom_point_rast(size = 0.30, alpha = 0.85, raster.dpi = 300) +
  ggrepel::geom_text_repel(
    data = cent, aes(x = UMAP1, y = UMAP2, label = num),
    inherit.aes = FALSE, family = JTM_FONT, fontface = "bold", size = 3.4,
    colour = "#111111", box.padding = 0.15, point.padding = 0.05,
    segment.colour = "#333333", segment.size = 0.35, min.segment.length = 0.25, seed = 42
  ) +
  scale_colour_manual(values = PAL_PB_MYE, labels = lbl_expr, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 3.6, alpha = 1))) +
  square_pad_coord(df$UMAP1, df$UMAP2, pad_mult = 1.08) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = unit(0.11, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 10.5, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = "right",
    legend.key = element_blank(),
    legend.key.height = unit(4.2, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 9.2, colour = "#111111"),
    legend.margin = margin(0, 2, 0, 0),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(8, 4, 6, 12)
  )

save_panel_pdf_png(p, "fig02", "A", width_in = 5.30, height_in = 4.25)
