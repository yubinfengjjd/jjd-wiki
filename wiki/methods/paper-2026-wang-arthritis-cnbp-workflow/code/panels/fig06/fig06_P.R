#!/usr/bin/env Rscript
# Fig 6P: GSE134420 mouse SIA synovial myeloid UMAP (15,483 cells, 10 subclusters 0..9 at res 0.5)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
vsc <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))
g13 <- vsc$GSE134420
df <- data.table(
  UMAP_1 = g13$umap[, 1],
  UMAP_2 = g13$umap[, 2],
  cl     = as.character(g13$meta$RNA_snn_res.0.5)
)
rm(vsc, g13); invisible(gc(FALSE))

cl_ord <- as.character(sort(as.integer(unique(df$cl))))
df[, cl := factor(cl, levels = cl_ord)]
pal10 <- setNames(c("#E4E99C","#C5E0A5","#6BB892","#46995C","#2C7A42",
                    "#B8B8D8","#8A78B8","#F4D484","#EB9A3E","#D65A28")[seq_along(cl_ord)], cl_ord)
cents <- df[, .(x = median(UMAP_1), y = median(UMAP_2)), by = cl]

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = cl)) +
  ggrastr::geom_point_rast(size = 0.35, alpha = 0.88, raster.dpi = 300) +
  geom_text(data = cents, aes(x = x, y = y, label = cl), inherit.aes = FALSE,
            family = JTM_FONT, fontface = "bold", size = 3.0, colour = "#111111") +
  scale_colour_manual(values = pal10, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.8, alpha = 1))) +
  square_pad_coord(df$UMAP_1, df$UMAP_2, pad_mult = 1.08) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22,
                   arrow = grid::arrow(length = unit(0.09, "inches"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 9.0),
    panel.grid = element_blank(),
    legend.position = "right",
    legend.key.height = unit(3.4, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.2),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(6, 4, 6, 12)
  )

save_panel_pdf_png(p, "fig06", "P", width_in = 4.40, height_in = 3.55)
