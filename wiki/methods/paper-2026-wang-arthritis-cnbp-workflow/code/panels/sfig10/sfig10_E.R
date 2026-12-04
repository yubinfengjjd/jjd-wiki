#!/usr/bin/env Rscript
# SFig 10E: GSE243917 synovial myeloid UMAP colored by 11 donors
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
df <- fread(file.path(root, "data_small", "val_gse243917_thin.tsv.gz"))
df <- df[is.finite(UMAP_1) & is.finite(UMAP_2)]
donors <- sort(unique(as.character(df$donor)))
df[, donor := factor(as.character(donor), levels = donors)]

pal_d <- setNames(rep(c("#A5A0CE", "#7EB6D6", "#9FD0A2", "#75B87B", "#F3AE9D", "#F0B96B",
                        "#E4CE7B", "#7AC4DC", "#6D94C5", "#5B7BB2", "#B9A5D1"), length.out = length(donors)), donors)

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = donor)) +
  ggrastr::geom_point_rast(size = 0.45, alpha = 0.82, raster.dpi = 300) +
  scale_colour_manual(values = pal_d, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.4, alpha = 1))) +
  labs(title = "GSE243917", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(2.2, "mm"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.2, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(2.8, "mm"),
    legend.text = element_text(size = 7.2, face = "bold"),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 4, 4, 4)
  )

save_panel_pdf_png(p, "sfig10", "E", width_in = 4.10, height_in = 3.10)
