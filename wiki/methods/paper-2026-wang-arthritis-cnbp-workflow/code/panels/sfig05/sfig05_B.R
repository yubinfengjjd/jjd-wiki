#!/usr/bin/env Rscript
# SFig 5B: PB myeloid TNFSF14 feature UMAP (s_wave2to4_pb_mye_contract.tsv.gz, yellow-green-purple palette)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_pb_mye_contract.tsv.gz"),
            select = c("UMAP_1", "UMAP_2", "TNFSF14"))
dt <- dt[is.finite(UMAP_1) & is.finite(UMAP_2) & is.finite(TNFSF14)]
setorder(dt, TNFSF14)
q99 <- max(quantile(dt$TNFSF14, 0.99, na.rm = TRUE), 1.0)
dt[, val_p := pmin(pmax(TNFSF14, 0), q99)]

p <- ggplot(dt, aes(x = UMAP_1, y = UMAP_2, colour = val_p)) +
  ggrastr::geom_point_rast(size = 0.18, alpha = 0.85, raster.dpi = 300) +
  scale_colour_gradientn(
    colours = c("#E8E8E8", "#FDE725", "#5EC962", "#21918C", "#3B528B", "#440154"),
    limits = c(0, q99), breaks = pretty_breaks(n = 4), name = NULL,
    guide = guide_colorbar(barwidth = unit(2.6, "mm"), barheight = unit(16, "mm"),
                           frame.colour = "#222222", frame.linewidth = 0.35)
  ) +
  square_pad_coord(dt$UMAP_1, dt$UMAP_2, pad_mult = 1.12) +
  labs(title = "TNFSF14", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.24, ylength = 0.24, arrow = grid::arrow(length = unit(0.09, "inches"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    plot.title = element_text(family = JTM_FONT, face = "bold", size = 9.0, hjust = 0.5),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.2),
    panel.grid = element_blank(),
    legend.position = c(0.88, 0.28),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.4),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(8, 6, 4, 10)
  )

save_panel_pdf_png(p, "sfig05", "B", width_in = 3.95, height_in = 2.75)
