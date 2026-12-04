#!/usr/bin/env Rscript
# SFig 10K: GSE211584 mouse ACLR/Sham UMAP colored by 6 samples (GSM6481125..GSM6481130)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
v <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))$GSE211584
df <- data.table(
  UMAP_1 = as.numeric(v$umap[, 1]),
  UMAP_2 = as.numeric(v$umap[, 2]),
  gsm = sub("_.*$", "", as.character(v$meta$orig.ident))
)
df <- df[is.finite(UMAP_1) & is.finite(UMAP_2)]
gsms <- sort(unique(df$gsm))
df[, gsm := factor(gsm, levels = gsms)]
pal_g <- setNames(c("#F2B6B0", "#B9D6A3", "#A4CDE2", "#D4B6DF", "#84A9D6", "#F1D48A"), gsms)

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = gsm)) +
  ggrastr::geom_point_rast(size = 0.28, alpha = 0.78, raster.dpi = 300) +
  scale_colour_manual(values = pal_g, name = NULL) +
  guides(colour = guide_legend(override.aes = list(size = 2.6, alpha = 1))) +
  labs(title = "GSE211584", x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(2.2, "mm"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.2, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(3.4, "mm"),
    legend.text = element_text(size = 7.4, face = "bold"),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(4, 4, 4, 4)
  )

save_panel_pdf_png(p, "sfig10", "K", width_in = 4.10, height_in = 3.05)
