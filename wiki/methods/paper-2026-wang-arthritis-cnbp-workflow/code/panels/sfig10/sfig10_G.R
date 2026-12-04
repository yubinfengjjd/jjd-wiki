#!/usr/bin/env Rscript
# SFig 10G: GSE134420 mouse SIA UMAP colored by condition (SIA_5, SIA_0, SIA_2, SIA_1) + 2D density contours
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
v <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))$GSE134420
df <- data.table(
  UMAP_1 = as.numeric(v$umap[, 1]),
  UMAP_2 = as.numeric(v$umap[, 2]),
  cond = sub("^GSM[0-9]+_", "", as.character(v$meta$orig.ident))
)
df <- df[is.finite(UMAP_1) & is.finite(UMAP_2)]
df[, cond := factor(cond, levels = c("SIA_5", "SIA_0", "SIA_2", "SIA_1"))]

pal_sia <- c("SIA_5" = "#89B5DC", "SIA_0" = "#F4DF8D", "SIA_2" = "#F1B7B1", "SIA_1" = "#B2D7A4")

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = cond)) +
  ggrastr::geom_point_rast(size = 0.30, alpha = 0.68, raster.dpi = 300) +
  geom_density_2d(linewidth = 0.35, alpha = 0.85, bins = 6, show.legend = FALSE) +
  scale_colour_manual(values = pal_sia, name = NULL) +
  guides(colour = guide_legend(override.aes = list(size = 3.0, shape = 15, alpha = 1))) +
  labs(title = "GSE134420", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(2.2, "mm"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.2, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(3.6, "mm"),
    legend.text = element_text(size = 7.8, face = "bold"),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 4, 4, 4)
  )

save_panel_pdf_png(p, "sfig10", "G", width_in = 3.68, height_in = 3.10)
