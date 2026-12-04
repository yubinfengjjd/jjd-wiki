#!/usr/bin/env Rscript
# SFig 11G: PB NK sub-UMAP (PBNK_3 + PBNK_9, n=37,042) colored by 8 frozen diseases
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
is_nk <- pb$meta$subcluster %in% c("PBNK_3", "PBNK_9")
dis_ord <- c("Healthy", "AS", "GA", "JIA", "JIA+TNF", "PsA", "RA", "Healthy+TNF")
df <- data.table(
  UMAP_1 = as.numeric(pb$umap[is_nk, 1]),
  UMAP_2 = as.numeric(pb$umap[is_nk, 2]),
  disease = as.character(pb$meta$disease[is_nk])
)[disease %in% dis_ord & is.finite(UMAP_1) & is.finite(UMAP_2)]
df[, disease := factor(disease, levels = dis_ord)]
pal_dis <- c("Healthy" = "#9EC1DE", "AS" = "#F4B4B0", "GA" = "#C5DE9A", "JIA" = "#C6A8D8",
             "JIA+TNF" = "#D97C42", "PsA" = "#B6CE82", "RA" = "#5D9E6C", "Healthy+TNF" = "#8858A8")

xlim_nk <- c(-4.8, 5.0)
ylim_nk <- c(-14.8, 4.4)

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = disease)) +
  ggrastr::geom_point_rast(size = 0.25, alpha = 0.72, raster.dpi = 300) +
  scale_colour_manual(values = pal_dis, name = NULL) +
  scale_x_continuous(limits = xlim_nk, expand = expansion(mult = 0.02)) +
  scale_y_continuous(limits = ylim_nk, expand = expansion(mult = 0.02)) +
  coord_fixed(ratio = 1) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.6, shape = 15, alpha = 1))) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(2.0, "mm"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    axis.title = element_text(size = 8.0, face = "bold"),
    legend.position = "right",
    legend.justification = "center",
    legend.key.height = unit(3.1, "mm"),
    legend.text = element_text(size = 7.0, face = "bold"),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(3, 3, 3, 3)
  )

save_panel_pdf_png(p, "sfig11", "G", width_in = 3.30, height_in = 2.75)
