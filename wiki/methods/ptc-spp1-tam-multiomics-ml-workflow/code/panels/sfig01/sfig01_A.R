#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 1 Panel A (Atomic Panel Script)
# Native Package: tidydr + ggplot2 (25-cluster 28,963-cell UMAP)
# Physical Size : 5.60 x 3.60 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(ggrepel)
  library(tidydr)
})

um <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_umap_cells.tsv"), data.table = FALSE)
stopifnot(nrow(um) > 20000, all(c("UMAP_1", "UMAP_2", "seurat_clusters") %in% names(um)))

cl_levels <- as.character(sort(unique(as.integer(um$seurat_clusters))))
um$cl_fac <- factor(as.character(um$seurat_clusters), levels = cl_levels)

# Saturated 25-cluster palette harmonized with original SFig 1A
pal_25 <- c(
  "#388E6C", "#4E9BB8", "#7BC29B", "#C5AE7E", "#BE524B",
  "#96B2D3", "#B99A72", "#8E6B58", "#5A4474", "#A4243B",
  "#A8846D", "#C8A464", "#AE9B48", "#3B7059", "#AC7F88",
  "#6B7898", "#3B578C", "#655E83", "#7F7F7F", "#D98E8E",
  "#D9B48A", "#C4B464", "#E62B2B", "#4B9E9B", "#8F63A8"
)
names(pal_25) <- as.character(0:24)
pal_use <- pal_25[cl_levels]

cents <- um %>%
  dplyr::group_by(cl_fac) %>%
  dplyr::summarise(
    UMAP_1 = stats::median(UMAP_1, na.rm = TRUE),
    UMAP_2 = stats::median(UMAP_2, na.rm = TRUE),
    n = dplyr::n(),
    .groups = "drop"
  )

p <- ggplot2::ggplot(um, ggplot2::aes(x = UMAP_1, y = UMAP_2, colour = cl_fac)) +
  ggplot2::geom_point(size = 0.36, alpha = 0.92, stroke = 0) +
  ggrepel::geom_text_repel(
    data = cents,
    ggplot2::aes(label = as.character(cl_fac)),
    colour = TOKEN_INK_PRIMARY,
    size = 2.65,
    fontface = "bold",
    family = TOKEN_FONT_FAMILY,
    box.padding = 0.08,
    point.padding = 0.02,
    min.segment.length = 0.5,
    segment.size = 0.25,
    segment.colour = "#555555",
    max.overlaps = Inf,
    show.legend = FALSE
  ) +
  ggplot2::scale_colour_manual(values = pal_use, name = NULL) +
  ggplot2::labs(x = "UMAP_1", y = "UMAP_2") +
  ggplot2::guides(
    colour = ggplot2::guide_legend(
      ncol = 2,
      override.aes = list(size = 2.6, alpha = 1)
    )
  ) +
  tidydr::theme_dr(
    xlength = 0.22,
    ylength = 0.22,
    arrow = grid::arrow(length = grid::unit(0.08, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    panel.grid        = ggplot2::element_blank(),
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.title        = ggplot2::element_text(size = 8.8, colour = TOKEN_INK_PRIMARY, face = "plain"),
    legend.position   = "right",
    legend.text       = ggplot2::element_text(size = 7.6, colour = TOKEN_INK_PRIMARY),
    legend.key.height = grid::unit(0.115, "in"),
    legend.key.width  = grid::unit(0.115, "in"),
    legend.spacing.x  = grid::unit(0.03, "in"),
    legend.margin     = ggplot2::margin(0, 2, 0, 2),
    plot.margin       = ggplot2::margin(14, 4, 4, 16)
  )

export_panel_ggplot(p, "sfig01", "A", width_in = 5.60, height_in = 3.60, dpi = 300L)
rm(list = ls()); gc()
