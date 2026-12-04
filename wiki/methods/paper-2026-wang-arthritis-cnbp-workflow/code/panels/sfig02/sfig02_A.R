#!/usr/bin/env Rscript
# SFig 2A: PB Harmony UMAP colored by 8 frozen PB diseases (pb_harmony_thin.rds; IA absent per e1286)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
pbh <- readRDS(file.path(root, "data_small", "pb_harmony_thin.rds"))
idx <- subsample_idx(nrow(pbh$meta), 100000L, 42L)
df <- data.table(UMAP_1 = pbh$umap[idx, 1], UMAP_2 = pbh$umap[idx, 2], disease = as.character(pbh$meta$disease[idx]))
rm(pbh); invisible(gc(FALSE))

dis_ord <- c("Healthy", "AS", "GA", "JIA", "JIA+TNF", "OA", "PsA", "RA", "TNF")
dis_ord <- dis_ord[dis_ord %in% unique(df$disease)]
df <- df[disease %in% dis_ord]
df[, disease := factor(disease, levels = dis_ord)]

pal_d <- c(
  "Healthy" = "#B8CBE5", "AS" = "#F0B9B3", "GA" = "#DFEAB2",
  "JIA" = "#F4D1DC", "JIA+TNF" = "#D4722A", "OA" = "#4B7BB0",
  "PsA" = "#B5DC96", "RA" = "#4D9A5A", "TNF" = "#9B7AB5"
)[dis_ord]

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = disease)) +
  ggrastr::geom_point_rast(size = 0.16, alpha = 0.65, raster.dpi = 300) +
  scale_colour_manual(values = pal_d, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 3.2, shape = 15, alpha = 1))) +
  square_pad_coord(df$UMAP_1, df$UMAP_2, pad_mult = 1.08) +
  labs(title = "PB", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(0.09, "inches"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 9.2, hjust = 0.5),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.4),
    panel.grid = element_blank(),
    legend.position = "right",
    legend.key.height = unit(4.0, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.8),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(8, 2, 6, 12)
  )

save_panel_pdf_png(p, "sfig02", "A", width_in = 4.35, height_in = 3.70)
