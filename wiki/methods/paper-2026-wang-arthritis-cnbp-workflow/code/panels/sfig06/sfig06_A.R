#!/usr/bin/env Rscript
# SFig 6A: Synovium myeloid UMAP colored by 4 frozen diseases (AS, OA, PsA, RA; IA absent per e1286)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
            select = c("UMAP_1", "UMAP_2", "disease"))
dis_ord <- c("AS", "OA", "PsA", "RA")
dt <- dt[disease %in% dis_ord & is.finite(UMAP_1) & is.finite(UMAP_2)]
dt[, disease := factor(disease, levels = dis_ord)]

pal_d <- c("AS" = "#F0B9B3", "OA" = "#6F8EC0", "PsA" = "#B6CE82", "RA" = "#5D9E6C")

p <- ggplot(dt, aes(x = UMAP_1, y = UMAP_2, colour = disease)) +
  ggrastr::geom_point_rast(size = 0.22, alpha = 0.72, raster.dpi = 300) +
  scale_colour_manual(values = pal_d, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.8, alpha = 1))) +
  square_pad_coord(dt$UMAP_1, dt$UMAP_2, pad_mult = 1.08) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(0.09, "inches"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.4),
    panel.grid = element_blank(),
    legend.position = "right",
    legend.key.height = unit(4.0, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.0),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(8, 4, 6, 12)
  )

save_panel_pdf_png(p, "sfig06", "A", width_in = 4.75, height_in = 3.70)
