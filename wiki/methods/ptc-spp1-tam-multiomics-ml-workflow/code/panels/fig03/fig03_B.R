#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel B (Atomic Panel Script · Iron Law 6 1:1 Topology)
# Native Package: Seurat::DotPlot(features = named_list) (L2)
#                 11 Physically Separated White-Gap Framed Facet Sub-Boxes
# Physical Size : 9.50 x 3.85 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(Seurat)
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(grid)
})

seu <- readRDS(file.path(DATA_DIR, "step05_myeloid_annotated.rds"))
dot_ref <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_dotplot_markers.tsv"), data.table = FALSE)
stopifnot(inherits(seu, "Seurat"), "mye_subtype" %in% colnames(seu@meta.data), nrow(dot_ref) > 100)

# Bottom-to-top row order so diagonal marker blocks ascend bottom-left -> top-right (matching ORIG Fig 3B)
sub_ord <- rev(c(
  "SPP1+ TAM", "unassigned", "Neut", "mDC", "Cycling Mye",
  "cDC2", "cDC1", "CD16+ mono", "CD14+ mono", "C1Q+ TAM", "APOC1+ TAM"
))
sub_ord <- intersect(sub_ord, unique(as.character(seu@meta.data$mye_subtype)))

# Group 48 markers by peak-expressing subtype into a named list for native Seurat::DotPlot multi-box faceting
gene_peak <- dot_ref %>%
  dplyr::group_by(gene) %>%
  dplyr::slice_max(scaled_expr, n = 1, with_ties = FALSE) %>%
  dplyr::ungroup() %>%
  dplyr::filter(gene %in% rownames(seu)) %>%
  dplyr::mutate(sub_idx = match(subtype, sub_ord)) %>%
  dplyr::arrange(sub_idx, dplyr::desc(scaled_expr))

stopifnot(nrow(gene_peak) == 48L)

blk_fac <- factor(gene_peak$sub_idx, levels = unique(gene_peak$sub_idx))
features_list <- split(gene_peak$gene, blk_fac)
names(features_list) <- sprintf("G%02d", seq_along(features_list))

seu$mye_subtype_ord <- factor(as.character(seu@meta.data$mye_subtype), levels = sub_ord)
Seurat::Idents(seu) <- seu$mye_subtype_ord

y_expr <- make_subtype_expr(sub_ord, bold_target = "SPP1+ TAM")
y_cols <- ifelse(sub_ord == "SPP1+ TAM", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)

# Native Seurat::DotPlot(features = named_list) produces physical white-gap faceted sub-boxes
p_base <- Seurat::DotPlot(
  object    = seu,
  features  = features_list,
  group.by  = "mye_subtype_ord",
  col.min   = -1.5,
  col.max   = 2.2,
  dot.scale = 4.6,
  scale     = TRUE
)
stopifnot(nrow(p_base$data) == 48L * length(sub_ord))

p_B <- p_base +
  ggplot2::facet_grid(~feature.groups, scales = "free_x", space = "free_x") +
  ggplot2::scale_colour_gradientn(
    name   = "Relative\nExpression",
    colors = c("#1B4985", "#6CA0C8", "#F2F2F2", "#D86A5A", "#8B0F1A"),
    values = scales::rescale(c(-1.5, -0.45, 0.0, 1.0, 2.2), from = c(-1.5, 2.2)),
    limits = c(-1.5, 2.2),
    breaks = c(-1, 0, 1, 2)
  ) +
  ggplot2::scale_size_continuous(
    name   = "Percentage\nExpressed",
    range  = c(0.6, 4.6),
    breaks = c(0, 25, 50, 75),
    limits = c(0, 100)
  ) +
  ggplot2::scale_y_discrete(labels = y_expr) +
  ggplot2::guides(
    size = ggplot2::guide_legend(
      order = 1,
      override.aes = list(colour = "#111111")
    ),
    colour = ggplot2::guide_colorbar(
      order = 2,
      barwidth = grid::unit(0.32, "cm"), barheight = grid::unit(1.85, "cm"),
      frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.50,
      ticks.colour = TOKEN_BORDER_BLACK
    )
  ) +
  ggplot2::labs(x = NULL, y = NULL) +
  ggplot2::theme_bw(base_size = 8.4, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    panel.grid        = ggplot2::element_blank(),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.55),
    panel.spacing     = grid::unit(3.2, "pt"),
    strip.background  = ggplot2::element_blank(),
    strip.text        = ggplot2::element_blank(),
    axis.ticks        = ggplot2::element_line(colour = "#222222", linewidth = 0.45),
    axis.ticks.length = grid::unit(2.2, "pt"),
    axis.text.y       = ggplot2::element_text(size = 8.0, colour = y_cols),
    axis.text.x       = ggplot2::element_text(angle = 90, hjust = 1, vjust = 0.5, size = 6.6, face = "italic", colour = TOKEN_INK_PRIMARY),
    legend.position   = "right",
    legend.box        = "vertical",
    legend.title      = ggplot2::element_text(size = 7.6, face = "plain", colour = TOKEN_INK_PRIMARY),
    legend.text       = ggplot2::element_text(size = 7.0, colour = TOKEN_INK_PRIMARY),
    legend.key        = ggplot2::element_blank(),
    legend.key.height = grid::unit(10, "pt"),
    legend.spacing.y  = grid::unit(4, "pt"),
    plot.margin       = ggplot2::margin(10, 6, 4, 4)
  )

export_panel_ggplot(p_B, "fig03", "B", width_in = 9.50, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
