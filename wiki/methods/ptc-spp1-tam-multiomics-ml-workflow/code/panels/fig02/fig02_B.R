#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel B (Atomic Panel Script)
# Native Package: tidydr::theme_dr (L2) — Epithelial MP-UMAP by Tissue Group
# Physical Size : 2.85 x 2.25 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(tidydr)
  library(grid)
})

mp_umap <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_mp_umap.tsv"), data.table = FALSE)
stopifnot(nrow(mp_umap) > 500, all(is.finite(mp_umap$umap_mp_1)), all(is.finite(mp_umap$umap_mp_2)))

tiss_ord <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
mp_umap$tissue_group <- factor(mp_umap$tissue_group, levels = tiss_ord)

p_B <- ggplot2::ggplot(mp_umap, ggplot2::aes(x = umap_mp_1, y = umap_mp_2, colour = tissue_group)) +
  ggplot2::geom_point(size = 0.62, alpha = 0.88, shape = 16, stroke = 0) +
  ggplot2::stat_ellipse(
    data = dplyr::filter(mp_umap, tissue_group == "Tumor(LN+)"),
    level = 0.72, linetype = "dashed", colour = "#222222", linewidth = 0.55
  ) +
  ggplot2::scale_colour_manual(values = W2_PAL_TISSUE3, labels = w2_fmt_tissue(tiss_ord), name = NULL) +
  ggplot2::labs(x = "umap_mp_1", y = "umap_mp_2") +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 2.4, alpha = 1))) +
  tidydr::theme_dr(
    xlength = 0.25, ylength = 0.25,
    arrow = grid::arrow(length = grid::unit(0.07, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    panel.grid        = ggplot2::element_blank(),
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.title        = ggplot2::element_text(size = 7.4, colour = TOKEN_INK_PRIMARY),
    legend.position   = c(0.26, 0.22),
    legend.text       = ggplot2::element_text(size = 6.6),
    legend.key.height = grid::unit(8, "pt"),
    legend.background = ggplot2::element_rect(fill = scales::alpha("white", 0.8), colour = NA),
    plot.margin       = ggplot2::margin(10, 4, 4, 8)
  )

export_panel_ggplot(p_B, "fig02", "B", width_in = 2.85, height_in = 2.25, dpi = 300L)
rm(list = ls()); gc()
