#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel L (Atomic Panel Script)
# Native Package: monocle::plot_cell_trajectory + ggridges::geom_density_ridges (L2)
# Data Source   : data_small/fig02/fig02_monocle2_epi_cds.rds (2,528 epithelial cells)
# Physical Size : 3.40 x 3.85 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig02", "fig02_helpers.R"))

suppressPackageStartupMessages({
  library(monocle)
  library(Biobase)
  library(ggplot2)
  library(tidydr)
  library(ggridges)
  library(patchwork)
  library(grid)
})

cds <- readRDS(file.path(DATA_DIR, "fig02", "fig02_monocle2_epi_cds.rds"))
stopifnot(inherits(cds, "CellDataSet"))

pd <- Biobase::pData(cds)
sub_ord <- c("IGSF1+ Malig", "nTFCs", "APOE+ Malig", "TM4SF1+ Malig", "C3+ Malig", "FN1+ Malig")
sub_ord <- intersect(sub_ord, unique(as.character(pd$subtype)))
pd$subtype_f <- factor(as.character(pd$subtype), levels = sub_ord)

# Top: Native Monocle2 DDRTree Pseudotime Trajectory with numbered black branch nodes
p_top <- monocle::plot_cell_trajectory(
  cds,
  color_by           = "Pseudotime",
  cell_size          = 0.48,
  show_branch_points = TRUE,
  show_tree          = TRUE,
  show_backbone      = TRUE,
  backbone_color     = "#111111"
) +
  ggplot2::scale_colour_gradientn(
    colors = c("#162B4E", "#376A96", "#7FB3D5", "#D6ECF8"),
    name   = "Pseudotime"
  ) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.22, "cm"), barheight = grid::unit(1.2, "cm"),
    frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.4
  )) +
  ggplot2::labs(x = "Component 1", y = "Component 2") +
  tidydr::theme_dr(
    xlength = 0.28, ylength = 0.28,
    arrow = grid::arrow(length = grid::unit(0.06, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    panel.grid       = ggplot2::element_blank(),
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.title       = ggplot2::element_text(size = 7.0, colour = TOKEN_INK_PRIMARY),
    legend.position  = "left",
    legend.title     = ggplot2::element_text(size = 6.6, face = "bold"),
    legend.text      = ggplot2::element_text(size = 6.0),
    plot.margin      = ggplot2::margin(10, 4, 2, 2)
  )

# Bottom: Native ggridges pseudotime density ridges across 6 epithelial subtypes
y_expr <- make_subtype_expr(sub_ord)
p_bot <- ggplot2::ggplot(pd, ggplot2::aes(x = Pseudotime, y = subtype_f, fill = subtype_f)) +
  ggridges::geom_density_ridges(scale = 1.45, alpha = 0.88, colour = TOKEN_BORDER_BLACK, linewidth = 0.35) +
  ggplot2::scale_fill_manual(values = W2_PAL_EPI_SUBTYPE) +
  ggplot2::scale_y_discrete(labels = y_expr) +
  ggplot2::labs(
    x = "Pseudotime",
    y = NULL
  ) +
  theme_npj_panel(base_size = 7.4, framed = FALSE) +
  ggplot2::theme(
    legend.position = "none",
    axis.text.y     = ggplot2::element_text(size = 6.8),
    axis.text.x     = ggplot2::element_text(size = 6.6),
    axis.title.x    = ggplot2::element_text(size = 7.4),
    plot.margin     = ggplot2::margin(2, 6, 3, 2)
  )

p_L <- (p_top / p_bot) + patchwork::plot_layout(heights = c(0.54, 0.46))
export_panel_ggplot(p_L, "fig02", "L", width_in = 3.40, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
