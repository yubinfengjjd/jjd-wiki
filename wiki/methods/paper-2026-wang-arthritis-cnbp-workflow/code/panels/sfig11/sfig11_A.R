#!/usr/bin/env Rscript
# SFig 11A: PB T/NK UMAP (233,323 cells, 10 frozen subclusters PBNK_0..9)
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
cl_map <- c(
  "PBNK_0" = "IL7R+RGS10+ T: 0",
  "PBNK_1" = "CD4+IL7R+ T: 1",
  "PBNK_2" = "CD8A+NKG7+ T: 2",
  "PBNK_3" = "FCGR3A+NCAM1+ NK: 3",
  "PBNK_4" = "CD8A+GZMB+ T: 4",
  "PBNK_5" = "CD3D+IL7R+ T: 5",
  "PBNK_6" = "CD4+CD28+ T: 6",
  "PBNK_7" = "NKG7+GZMB+ T/NK: 7",
  "PBNK_8" = "Low-CD3 T/NK: 8",
  "PBNK_9" = "FCGR3A+GNLY+ NK: 9"
)
ord <- paste0("PBNK_", 0:9)
df <- data.table(
  UMAP_1 = as.numeric(pb$umap[, 1]),
  UMAP_2 = as.numeric(pb$umap[, 2]),
  subcluster = as.character(pb$meta$subcluster)
)[subcluster %in% ord & is.finite(UMAP_1) & is.finite(UMAP_2)]
df[, label := factor(unname(cl_map[subcluster]), levels = unname(cl_map[ord]))]
df[, cid := sub("^PBNK_", "", subcluster)]
cent <- df[, .(UMAP_1 = median(UMAP_1), UMAP_2 = median(UMAP_2)), by = cid]

pal_10 <- setNames(c("#D4B5D8", "#F2B6B0", "#E8DD94", "#A4CBE4", "#8AC98E",
                     "#B8C798", "#F1B982", "#C9B3E0", "#B5D6C8", "#759DC8"), levels(df$label))
lbl_expr <- make_sup_expr_vec(levels(df$label), bold_face = TRUE)
names(lbl_expr) <- levels(df$label)

p <- ggplot(df, aes(x = UMAP_1, y = UMAP_2, colour = label)) +
  ggrastr::geom_point_rast(size = 0.16, alpha = 0.78, raster.dpi = 300) +
  geom_text(data = cent, aes(x = UMAP_1, y = UMAP_2, label = cid), inherit.aes = FALSE,
            family = JTM_FONT, fontface = "bold", size = 2.8, colour = "#111111") +
  scale_colour_manual(values = pal_10, labels = lbl_expr, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.4, alpha = 1))) +
  labs(x = "UMAP1", y = "UMAP2") +
  tidydr::theme_dr(xlength = 0.22, ylength = 0.22, arrow = grid::arrow(length = unit(2.0, "mm"), type = "closed")) +
  theme(
    text = element_text(family = JTM_FONT, face = "bold", colour = "#111111"),
    axis.title = element_text(size = 8.0, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(2.8, "mm"),
    legend.text = element_text(size = 6.8, face = "bold"),
    panel.grid = element_blank(),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(3, 3, 3, 3)
  )

save_panel_pdf_png(p, "sfig11", "A", width_in = 4.15, height_in = 2.85)
