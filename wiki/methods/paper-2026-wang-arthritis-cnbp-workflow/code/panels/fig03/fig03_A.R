#!/usr/bin/env Rscript
# Fig 3A: Synovium Myeloid 8-subcluster UMAP with centroid labels + tidydr L-arrows + right dot legend
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(ggrastr)
  library(tidydr)
  library(ggrepel)
})

root <- resolve_paper_root()
synm <- readRDS(file.path(root, "data_small", "syn_mye_thin.rds"))
df <- data.frame(
  UMAP1 = synm$umap[, 1],
  UMAP2 = synm$umap[, 2],
  subcluster = factor(as.character(synm$meta$subcluster), levels = SYN_MYE_LEVELS)
)
rm(synm); invisible(gc(FALSE))

cent <- aggregate(cbind(UMAP1, UMAP2) ~ subcluster, df, median)
cent$num <- sub("^SynMye_", "", as.character(cent$subcluster))
lbl_expr <- make_sup_expr_vec(SYN_MYE_LABELS[SYN_MYE_LEVELS], bold_face = TRUE)
names(lbl_expr) <- SYN_MYE_LEVELS

p <- ggplot(df, aes(x = UMAP1, y = UMAP2, colour = subcluster)) +
  ggrastr::geom_point_rast(size = 0.30, alpha = 0.85, raster.dpi = 300) +
  ggrepel::geom_text_repel(
    data = cent, aes(x = UMAP1, y = UMAP2, label = num),
    inherit.aes = FALSE, family = JTM_FONT, fontface = "bold", size = 3.5,
    colour = "#111111", box.padding = 0.14, point.padding = 0.05,
    segment.colour = "#333333", segment.size = 0.35, min.segment.length = 0.25, seed = 42
  ) +
  scale_colour_manual(values = PAL_SYN_MYE, labels = lbl_expr, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 3.6, alpha = 1))) +
  square_pad_coord(df$UMAP1, df$UMAP2, pad_mult = 1.08) +
  labs(title = "Synovium myeloid", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = unit(0.11, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 10.5, hjust = 0.35, margin = margin(b = 2)),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 9.8, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = "right",
    legend.key = element_blank(),
    legend.key.height = unit(4.4, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.8, colour = "#111111"),
    legend.margin = margin(0, 2, 0, 0),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 4, 6, 10)
  )

save_panel_pdf_png(p, "fig03", "A", width_in = 4.70, height_in = 3.55)
