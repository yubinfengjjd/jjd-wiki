#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel H (Atomic Panel Script)
# Native Package: monocle::plot_cell_trajectory (Real DDRTree + Branch Nodes)
# Physical Size : 3.25 x 3.15 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(monocle)
  library(ggplot2)
  library(patchwork)
  library(grid)
})

cds <- readRDS(file.path(DATA_DIR, "fig03", "fig03_monocle2_macro_cds.rds"))
stopifnot(inherits(cds, "CellDataSet"), ncol(cds) > 200)

sub_ord <- c("APOC1+ TAM", "C1Q+ TAM", "Cycling Mye", "SPP1+ TAM")
Biobase::pData(cds)$subtype <- factor(as.character(Biobase::pData(cds)$subtype), levels = sub_ord)
leg_expr <- make_subtype_expr(sub_ord, bold_target = "SPP1+ TAM")

p_H1 <- monocle::plot_cell_trajectory(
  cds, color_by = "Pseudotime",
  cell_size = 0.62, show_branch_points = TRUE, show_tree = TRUE,
  cell_name_size = 2.0, branch_point_size = 2.2
) +
  ggplot2::scale_color_gradientn(
    colors = c("#162B52", "#2D6496", "#6EA8CE", "#B9DCF0"),
    name = "Pseudotime"
  ) +
  ggplot2::guides(color = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.24, "cm"), barheight = grid::unit(1.25, "cm"),
    frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.45
  )) +
  ggplot2::labs(x = NULL, y = "Component 2") +
  theme_npj_panel(base_size = 7.4, framed = TRUE) +
  ggplot2::theme(
    panel.border    = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.70),
    axis.text       = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(),
    axis.title.y    = ggplot2::element_text(size = 7.2),
    legend.position = "right",
    legend.title    = ggplot2::element_text(size = 6.6, face = "bold"),
    legend.text     = ggplot2::element_text(size = 6.0),
    plot.margin     = ggplot2::margin(6, 4, 2, 4)
  )

p_H2 <- monocle::plot_cell_trajectory(
  cds, color_by = "subtype",
  cell_size = 0.62, show_branch_points = TRUE, show_tree = TRUE,
  cell_name_size = 2.0, branch_point_size = 2.2
) +
  ggplot2::scale_color_manual(values = TOKEN_PAL_MACRO4, labels = leg_expr, name = "Celltype") +
  ggplot2::guides(color = ggplot2::guide_legend(override.aes = list(size = 2.2))) +
  ggplot2::labs(x = "Component 1", y = "Component 2") +
  theme_npj_panel(base_size = 7.4, framed = TRUE) +
  ggplot2::theme(
    panel.border      = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.70),
    axis.text         = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(),
    axis.title        = ggplot2::element_text(size = 7.2),
    legend.position   = "right",
    legend.key.height = grid::unit(8.5, "pt"),
    legend.title      = ggplot2::element_text(size = 6.6, face = "bold"),
    legend.text       = ggplot2::element_text(size = 6.2, hjust = 0),
    plot.margin       = ggplot2::margin(2, 4, 4, 4)
  )

p_H <- (p_H1 / p_H2) + patchwork::plot_layout(heights = c(0.49, 0.51))
export_panel_ggplot(p_H, "fig03", "H", width_in = 3.25, height_in = 3.15, dpi = 300L)
rm(list = ls()); gc()
