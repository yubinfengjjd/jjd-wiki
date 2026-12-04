#!/usr/bin/env Rscript
# Fig 7A: Synovium T/NK UMAP (49,259 cells, 7 subclusters SynTNK_0..6 incl. RGS10+ T & CD56+CD16- NK)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_syn_tnk_contract.tsv.gz"),
            select = c("subcluster", "UMAP_1", "UMAP_2"))
dt <- dt[subcluster %in% SYN_TNK_LEVELS & is.finite(UMAP_1) & is.finite(UMAP_2)]
dt[, subcluster := factor(subcluster, levels = SYN_TNK_LEVELS)]
dt[, cl_idx := as.integer(subcluster) - 1L]

cent <- dt[, .(UMAP_1 = median(UMAP_1), UMAP_2 = median(UMAP_2)), by = .(subcluster, cl_idx)]
lbl_vec <- make_sup_expr_vec(SYN_TNK_LABELS[SYN_TNK_LEVELS], bold_face = TRUE)
names(lbl_vec) <- SYN_TNK_LEVELS

p <- ggplot(dt, aes(x = UMAP_1, y = UMAP_2, colour = subcluster)) +
  ggrastr::geom_point_rast(size = 0.22, alpha = 0.85, raster.dpi = 300) +
  geom_text(data = cent, aes(x = UMAP_1, y = UMAP_2, label = cl_idx),
            inherit.aes = FALSE, family = JTM_FONT, fontface = "bold", size = 3.0, colour = "#111111") +
  scale_colour_manual(values = PAL_SYN_TNK, labels = lbl_vec, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1))) +
  square_pad_coord(dt$UMAP_1, dt$UMAP_2, pad_mult = 1.08) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = unit(0.09, "inches"), type = "closed")
  ) +
  theme(
    text = element_text(family = JTM_FONT, colour = "#111111"),
    axis.title = element_text(family = JTM_FONT, face = "bold", size = 8.8, colour = "#111111"),
    panel.grid = element_blank(),
    legend.position = "right",
    legend.key.height = unit(3.4, "mm"),
    legend.key.width  = unit(2.8, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.6, colour = "#111111"),
    legend.margin = margin(0, 2, 0, -4),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(8, 2, 6, 12)
  )

save_panel_pdf_png(p, "fig07", "A", width_in = 3.80, height_in = 2.90)
