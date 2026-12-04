#!/usr/bin/env Rscript
# Fig 5A: Synovium myeloid UMAP colored by REACTOME_PYRUVATE_METABOLISM AUCell (42,634 cells)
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
            select = c("UMAP_1", "UMAP_2", "REACTOME_PYRUVATE"))
dt <- dt[is.finite(UMAP_1) & is.finite(UMAP_2) & is.finite(REACTOME_PYRUVATE)]
setorder(dt, REACTOME_PYRUVATE)

q_cap <- quantile(dt$REACTOME_PYRUVATE, c(0.02, 0.99), na.rm = TRUE)
dt[, val_plot := pmin(pmax(REACTOME_PYRUVATE, q_cap[1]), q_cap[2])]

p <- ggplot(dt, aes(x = UMAP_1, y = UMAP_2, colour = val_plot)) +
  ggrastr::geom_point_rast(size = 0.28, alpha = 0.85, raster.dpi = 300) +
  scale_colour_gradientn(
    colours = c("#78B987", "#A8D5A0", "#F1E9AA", "#E8986A", "#B32026"),
    name = "AUCell",
    breaks = pretty_breaks(n = 4),
    guide = guide_colorbar(
      barwidth = unit(2.8, "mm"),
      barheight = unit(18, "mm"),
      ticks.colour = "#111111",
      frame.colour = "#222222",
      frame.linewidth = 0.35
    )
  ) +
  square_pad_coord(dt$UMAP_1, dt$UMAP_2, pad_mult = 1.15) +
  labs(title = "Pyruvate metabolism", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = unit(0.10, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 10.2, hjust = 0.5, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 9.2, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = c(0.92, 0.80),
    legend.title = element_text(family = JTM_FONT, face = "bold", size = 8.4),
    legend.text  = element_text(family = JTM_FONT, face = "bold", size = 8.0),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 14, 6, 12)
  )

save_panel_pdf_png(p, "fig05", "A", width_in = 3.80, height_in = 3.55)
