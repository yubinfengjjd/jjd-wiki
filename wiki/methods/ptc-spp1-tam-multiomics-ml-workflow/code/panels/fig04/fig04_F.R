#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel F (Atomic Panel Script · Native tidydr L2)
# Visium Spot UMAP by LN Status: PTC(LN-) Charcoal Black vs PTC(LN+) Olive-Yellow
# Physical Size : 3.45 x 2.55 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig04", "fig04_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
  library(tidydr)
  library(grid)
})

sp_umap <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_umap.tsv"), data.table = FALSE)
stopifnot(nrow(sp_umap) > 1000, all(is.finite(sp_umap$UMAP_1)), all(is.finite(sp_umap$UMAP_2)))

sp_umap$ln_f <- factor(as.character(sp_umap$ln_status), levels = c("PTC(LN-)", "PTC(LN+)"))
min_sym <- intToUtf8(0x2212L)
leg_expr <- parse(text = c(
  paste0('paste("PTC(LN"^"', min_sym, '"*")")'),
  'paste("PTC(LN"^"+"*")")'
))

p_F <- ggplot2::ggplot(sp_umap, ggplot2::aes(x = UMAP_1, y = UMAP_2, colour = ln_f)) +
  ggplot2::geom_point(size = 0.28, alpha = 0.88, shape = 16, stroke = 0) +
  ggplot2::scale_colour_manual(
    values = c("PTC(LN-)" = "#1C1C1C", "PTC(LN+)" = "#C8C848"),
    labels = leg_expr,
    name   = NULL
  ) +
  ggplot2::labs(x = "UMAP_1", y = "UMAP_2") +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 2.6, alpha = 1))) +
  tidydr::theme_dr(
    xlength = 0.26, ylength = 0.26,
    arrow = grid::arrow(length = grid::unit(0.07, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    panel.grid       = ggplot2::element_blank(),
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.title       = ggplot2::element_text(size = 7.4, colour = TOKEN_INK_PRIMARY),
    legend.position  = "right",
    legend.text      = ggplot2::element_text(size = 6.8, colour = TOKEN_INK_PRIMARY),
    legend.key.size  = grid::unit(9, "pt"),
    plot.margin      = ggplot2::margin(6, 4, 4, 10)
  )

export_panel_ggplot(p_F, "fig04", "F", width_in = 3.45, height_in = 2.55, dpi = 300L)
rm(list = ls()); gc()
