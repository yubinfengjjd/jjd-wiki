#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 1 Panel B (Atomic Panel Script)
# Native Package: tidydr::theme_dr (L2) — 28,963-cell Global UMAP
# Physical Size : 3.85 x 3.55 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(ggrepel)
  library(tidydr)
  library(grid)
})

um <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_umap_cells.tsv"), data.table = FALSE)
stopifnot(nrow(um) > 20000, all(is.finite(um$UMAP_1)), all(is.finite(um$UMAP_2)))

ct_ord <- c("T cell", "B cell", "Throcytes", "Fib", "NK cell", "Plasma", "Myeloid", "Endo")
um$celltype <- factor(um$celltype, levels = ct_ord)

cent <- um %>%
  dplyr::group_by(celltype) %>%
  dplyr::summarise(x = stats::median(UMAP_1), y = stats::median(UMAP_2), .groups = "drop")

n_lbl <- paste0("n = ", format(nrow(um), big.mark = ","), " cells")
xr <- range(um$UMAP_1); yr <- range(um$UMAP_2)

p_B <- ggplot2::ggplot(um, ggplot2::aes(x = UMAP_1, y = UMAP_2, colour = celltype)) +
  ggplot2::geom_point(size = 0.34, alpha = 0.90, shape = 16, stroke = 0) +
  ggrepel::geom_text_repel(
    data = cent, ggplot2::aes(x = x, y = y, label = as.character(celltype)),
    inherit.aes = FALSE, colour = TOKEN_INK_PRIMARY,
    size = 2.85, fontface = "bold", family = TOKEN_FONT_FAMILY,
    bg.color = "white", bg.r = 0.16,
    box.padding = 0.20, point.padding = 0.08,
    min.segment.length = 0.35, segment.size = 0.30, segment.colour = "#555555",
    max.overlaps = 20, seed = 42
  ) +
  ggplot2::annotate(
    "text", x = xr[1] + 0.02 * diff(xr), y = yr[2] - 0.06 * diff(yr),
    label = n_lbl, hjust = 0, vjust = 1,
    fontface = "bold.italic", size = 2.9, colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::scale_colour_manual(values = W2_PAL_FIG1_CT8) +
  ggplot2::labs(x = "UMAP_1", y = "UMAP_2") +
  tidydr::theme_dr(
    xlength = 0.24, ylength = 0.24,
    arrow = grid::arrow(length = grid::unit(0.08, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    legend.position  = "none",
    panel.grid       = ggplot2::element_blank(),
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.title       = ggplot2::element_text(size = 8.4, colour = TOKEN_INK_PRIMARY),
    plot.margin      = ggplot2::margin(14, 4, 4, 8)
  )

export_panel_ggplot(p_B, "fig01", "B", width_in = 3.85, height_in = 3.55, dpi = 300L)
rm(list = ls()); gc()
