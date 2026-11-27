#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel C (Atomic Panel Script)
# Native Package: tidydr::theme_dr (L2) — Epithelial MP-UMAP Colored by MP8 UCell
# Physical Size : 2.95 x 2.25 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(tidydr)
  library(grid)
})

mp_umap  <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_mp_umap.tsv"), data.table = FALSE)
mp_ucell <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_mp_ucell_scores.tsv"), data.table = FALSE)
mp_join  <- mp_umap %>% dplyr::left_join(mp_ucell %>% dplyr::select(cell_id, MP8_UCell), by = "cell_id")
stopifnot(nrow(mp_join) > 500, all(is.finite(mp_join$MP8_UCell)))

mp_ord <- mp_join[order(mp_join$MP8_UCell), ]

p_C <- ggplot2::ggplot(mp_ord, ggplot2::aes(x = umap_mp_1, y = umap_mp_2, colour = MP8_UCell)) +
  ggplot2::geom_point(size = 0.62, alpha = 0.90, shape = 16, stroke = 0) +
  ggplot2::stat_ellipse(
    data = dplyr::filter(mp_join, tissue_group == "Tumor(LN+)"),
    ggplot2::aes(x = umap_mp_1, y = umap_mp_2),
    inherit.aes = FALSE, level = 0.72, linetype = "dashed", colour = "#222222", linewidth = 0.55
  ) +
  ggplot2::annotate("text", x = -Inf, y = -Inf, label = "MP8", hjust = -0.25, vjust = -0.55,
                    fontface = "bold", size = 3.0, colour = TOKEN_INK_PRIMARY) +
  ggplot2::scale_colour_gradientn(colors = c("#E8F3EC", "#88C9A1", "#3B7EA8", "#1B2E5C"), name = "MP8") +
  ggplot2::labs(x = "umap_mp_1", y = "umap_mp_2") +
  ggplot2::guides(colour = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.24, "cm"), barheight = grid::unit(1.5, "cm"),
    frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.4
  )) +
  tidydr::theme_dr(
    xlength = 0.25, ylength = 0.25,
    arrow = grid::arrow(length = grid::unit(0.07, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    panel.grid       = ggplot2::element_blank(),
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.title       = ggplot2::element_text(size = 7.4, colour = TOKEN_INK_PRIMARY),
    legend.position  = "right",
    legend.title     = ggplot2::element_text(size = 6.8, face = "bold"),
    legend.text      = ggplot2::element_text(size = 6.2),
    plot.margin      = ggplot2::margin(10, 4, 4, 8)
  )

export_panel_ggplot(p_C, "fig02", "C", width_in = 2.95, height_in = 2.25, dpi = 300L)
rm(list = ls()); gc()
