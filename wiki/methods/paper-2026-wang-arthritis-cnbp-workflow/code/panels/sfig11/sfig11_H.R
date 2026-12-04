#!/usr/bin/env Rscript
# SFig 11H: PB NK sub-UMAP stratified directly by REAL frozen NCAM1 & FCGR3A expression
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
  library(ggrastr)
  library(tidydr)
})

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_tnk_thin.rds"))
is_nk <- pb$meta$subcluster %in% c("PBNK_3", "PBNK_9")
nc <- as.numeric(pb$expr_key["NCAM1", is_nk])
fc <- as.numeric(pb$expr_key["FCGR3A", is_nk])

grp <- ifelse(nc > 0 & fc == 0, "CD56+CD16- NK",
       ifelse(nc == 0 & fc > 0, "CD56-CD16+ NK",
       ifelse(nc > 0 & fc > 0,  "CD56+CD16+ NK", "CD56-CD16- NK")))
ord <- c("CD56+CD16- NK", "CD56-CD16+ NK", "CD56+CD16+ NK", "CD56-CD16- NK")
df <- data.table(
  UMAP_1 = as.numeric(pb$umap[is_nk, 1]),
  UMAP_2 = as.numeric(pb$umap[is_nk, 2]),
  grp = factor(grp, levels = ord)
)[is.finite(UMAP_1) & is.finite(UMAP_2)]

pal_nk <- c("CD56+CD16- NK" = "#94B9DF", "CD56-CD16+ NK" = "#B4D69C",
            "CD56+CD16+ NK" = "#E0B4B0", "CD56-CD16- NK" = "#C8C2DC")
lbl_expr <- make_sup_expr_vec(ord, bold_face = TRUE)
names(lbl_expr) <- ord

xlim_nk <- c(-4.8, 5.0)
ylim_nk <- c(-14.8, 4.4)

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = grp)) +
  ggrastr::geom_point_rast(size = 0.25, alpha = 0.78, raster.dpi = 300) +
  scale_colour_manual(values = pal_nk, labels = lbl_expr, name = NULL) +
  scale_x_continuous(limits = xlim_nk, expand = expansion(mult = 0.02)) +
  scale_y_continuous(limits = ylim_nk, expand = expansion(mult = 0.02)) +
  coord_fixed(ratio = 1) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.6, alpha = 1))) +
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

save_panel_pdf_png(p, "sfig11", "H", width_in = 3.30, height_in = 2.75)
