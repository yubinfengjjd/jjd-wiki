#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel M (Atomic Panel Script)
# Native Package: monocle::plot_cell_trajectory (L2) — 2x2 Celltype + CD44/CAV1/EPCAM
# Data Source   : data_small/fig02/fig02_monocle2_epi_cds.rds
# Physical Size : 5.10 x 3.75 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(patchwork)
  library(grid)
})

cds <- readRDS(file.path(DATA_DIR, "fig02", "fig02_monocle2_epi_cds.rds"))
stopifnot(inherits(cds, "CellDataSet"), all(c("CD44", "CAV1", "EPCAM") %in% rownames(cds)))

sub_ord <- c("IGSF1+ Malig", "nTFCs", "APOE+ Malig", "TM4SF1+ Malig", "C3+ Malig", "FN1+ Malig")
sub_ord <- intersect(sub_ord, unique(as.character(Biobase::pData(cds)$subtype)))
Biobase::pData(cds)$subtype_f <- factor(as.character(Biobase::pData(cds)$subtype), levels = sub_ord)

# Attach log1p gene expression to pData for clean continuous color control inside native plot_cell_trajectory
expr_m <- Biobase::exprs(cds)
for (g in c("CD44", "CAV1", "EPCAM")) {
  v <- as.numeric(expr_m[g, ])
  q98 <- stats::quantile(v[v > 0], 0.98, na.rm = TRUE)
  if (!is.finite(q98) || q98 <= 0) q98 <- max(v, na.rm = TRUE)
  Biobase::pData(cds)[[paste0("expr_", g)]] <- pmin(v, q98) / max(q98, 1e-6)
}

leg_expr <- make_subtype_expr(sub_ord)

p_ct <- monocle::plot_cell_trajectory(
  cds,
  color_by           = "subtype_f",
  cell_size          = 0.42,
  show_branch_points = TRUE,
  show_tree          = TRUE,
  show_backbone      = TRUE,
  backbone_color     = "#111111"
) +
  ggplot2::scale_colour_manual(values = W2_PAL_EPI_SUBTYPE, labels = leg_expr, name = "Celltype") +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 2.2, alpha = 1))) +
  ggplot2::theme_void(base_size = 7.2, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    legend.position   = "right",
    legend.title      = ggplot2::element_text(size = 6.8, face = "bold"),
    legend.text       = ggplot2::element_text(size = 6.2),
    legend.key.height = grid::unit(8.5, "pt"),
    plot.margin       = ggplot2::margin(8, 2, 2, 4)
  )

make_gene_traj <- function(g, show_leg = FALSE, show_axes = FALSE) {
  p <- monocle::plot_cell_trajectory(
    cds,
    color_by           = paste0("expr_", g),
    cell_size          = 0.42,
    show_branch_points = TRUE,
    show_tree          = TRUE,
    show_backbone      = TRUE,
    backbone_color     = "#111111"
  ) +
    ggplot2::scale_colour_gradientn(
      colors = c("#3B2870", "#2C7BB6", "#4BB39A", "#C7E968", "#FDE725"),
      limits = c(0, 1), breaks = c(0.08, 0.92), labels = c("Low", "High"),
      name   = "Exp."
    ) +
    ggplot2::labs(title = g, x = if (show_axes) "Component 1" else NULL, y = if (show_axes) "Component 2" else NULL) +
    ggplot2::guides(colour = ggplot2::guide_colorbar(
      barwidth = grid::unit(0.22, "cm"), barheight = grid::unit(1.2, "cm"),
      frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.4
    ))
  if (show_axes) {
    p <- p + theme_npj_panel(base_size = 7.0, framed = FALSE) +
      ggplot2::theme(
        axis.text       = ggplot2::element_blank(),
        axis.ticks      = ggplot2::element_blank(),
        axis.title      = ggplot2::element_text(size = 6.8),
        plot.title      = ggplot2::element_text(size = 7.8, face = "bold.italic", hjust = 0.80, margin = ggplot2::margin(b = -6)),
        legend.position = if (show_leg) "right" else "none",
        plot.margin     = ggplot2::margin(2, 2, 4, 4)
      )
  } else {
    p <- p + ggplot2::theme_void(base_size = 7.0, base_family = TOKEN_FONT_FAMILY) +
      ggplot2::theme(
        plot.title      = ggplot2::element_text(size = 7.8, face = "bold.italic", hjust = 0.80, margin = ggplot2::margin(b = -6)),
        legend.position = if (show_leg) "right" else "none",
        legend.title    = ggplot2::element_text(size = 6.6, face = "bold"),
        legend.text     = ggplot2::element_text(size = 6.0),
        plot.margin     = ggplot2::margin(4, 4, 2, 2)
      )
  }
  p
}

p_M <- ((p_ct | make_gene_traj("CD44", show_leg = FALSE, show_axes = FALSE)) /
        (make_gene_traj("CAV1", show_leg = FALSE, show_axes = TRUE) | make_gene_traj("EPCAM", show_leg = TRUE, show_axes = FALSE))) +
  patchwork::plot_annotation(
    theme = ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "white", colour = NA)
    )
  )

export_panel_ggplot(p_M, "fig02", "M", width_in = 5.10, height_in = 3.75, dpi = 300L)
rm(list = ls()); gc()
