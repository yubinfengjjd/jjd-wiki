#!/usr/bin/env Rscript
# SFig 11B: PB NK/T UMAP colored by 8 frozen discovery diseases
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_tnk_thin.rds"))
dis_ord <- c("Healthy", "AS", "GA", "JIA", "JIA+TNF", "PsA", "RA", "Healthy+TNF")
df <- data.table(
  UMAP_1 = as.numeric(pb$umap[, 1]),
  UMAP_2 = as.numeric(pb$umap[, 2]),
  disease = as.character(pb$meta$disease)
)[disease %in% dis_ord & is.finite(UMAP_1) & is.finite(UMAP_2)]
df[, disease := factor(disease, levels = dis_ord)]
pal_dis <- c("Healthy" = "#9EC1DE", "AS" = "#F4B4B0", "GA" = "#C5DE9A", "JIA" = "#C6A8D8",
             "JIA+TNF" = "#D97C42", "PsA" = "#B6CE82", "RA" = "#5D9E6C", "Healthy+TNF" = "#8858A8")

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = disease)) +
  ggrastr::geom_point_rast(size = 0.16, alpha = 0.72, raster.dpi = 300) +
  scale_colour_manual(values = pal_dis, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.8, shape = 15, alpha = 1))) +
  labs(title = "PB NK/T", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(2.0, "mm"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    plot.title = element_text(size = 9.2, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.0, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(3.1, "mm"),
    legend.text = element_text(size = 7.2, face = "bold"),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(3, 3, 3, 3)
  )

save_panel_pdf_png(p, "sfig11", "B", width_in = 3.65, height_in = 2.85)
