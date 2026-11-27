#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 1 Panel H (Atomic Panel Script)
# Myeloid scDist Bidirectional Gene Condition Difference Barplot
# Physical Size : 2.95 x 4.80 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(scales)
  library(grid)
})

scgenes <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_scdist_myeloid_genes.tsv"), data.table = FALSE)
stopifnot(nrow(scgenes) >= 10, all(is.finite(scgenes$condition_difference_score)))

scgenes <- scgenes %>%
  dplyr::mutate(
    sign_grp = ifelse(condition_difference_score >= 0, "Positive", "Negative"),
    gene     = factor(gene, levels = gene[order(condition_difference_score)])
  )
lim_h <- max(abs(scgenes$condition_difference_score), na.rm = TRUE) * 1.15
n_g <- nrow(scgenes)

p_H <- ggplot2::ggplot(scgenes, ggplot2::aes(x = condition_difference_score, y = gene, fill = sign_grp)) +
  ggplot2::geom_col(width = 0.72, colour = "#222222", linewidth = 0.25) +
  ggplot2::geom_vline(xintercept = 0, colour = TOKEN_BORDER_BLACK, linewidth = 0.55) +
  ggplot2::scale_fill_manual(values = c("Negative" = "#296097", "Positive" = "#B2DB87"), name = NULL) +
  ggplot2::scale_x_continuous(limits = c(-lim_h, lim_h), breaks = scales::pretty_breaks(n = 5)) +
  ggplot2::annotate(
    "text", x = -lim_h * 0.94, y = n_g * 0.67,
    label = paste0("Higher in\nTumor(LN", intToUtf8(0x2212L), ")"),
    hjust = 0, size = 2.30, colour = "#296097", fontface = "bold", lineheight = 0.95
  ) +
  ggplot2::annotate(
    "segment", x = -lim_h * 0.10, xend = -lim_h * 0.90, y = n_g * 0.545, yend = n_g * 0.545,
    colour = TOKEN_BORDER_BLACK, linewidth = 0.55,
    arrow = grid::arrow(length = grid::unit(1.7, "mm"), type = "closed")
  ) +
  ggplot2::annotate(
    "segment", x = lim_h * 0.10, xend = lim_h * 0.90, y = n_g * 0.495, yend = n_g * 0.495,
    colour = TOKEN_BORDER_BLACK, linewidth = 0.55,
    arrow = grid::arrow(length = grid::unit(1.7, "mm"), type = "closed")
  ) +
  ggplot2::annotate(
    "text", x = lim_h * 0.94, y = n_g * 0.37,
    label = "Higher in\nTumor(LN+)",
    hjust = 1, size = 2.30, colour = "#4B7E2D", fontface = "bold", lineheight = 0.95
  ) +
  ggplot2::labs(
    x = "Condition difference",
    y = NULL
  ) +
  theme_npj_panel(base_size = 8.0, framed = TRUE) +
  ggplot2::theme(
    panel.border      = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.80),
    axis.text.y       = ggplot2::element_text(size = 7.0, face = "italic", colour = TOKEN_INK_PRIMARY),
    axis.text.x       = ggplot2::element_text(size = 7.0),
    axis.title.x      = ggplot2::element_text(size = 8.0),
    legend.position   = c(0.76, 0.12),
    legend.background = ggplot2::element_rect(fill = "white", colour = TOKEN_BORDER_BLACK, linewidth = 0.40),
    legend.key.size   = grid::unit(8, "pt"),
    legend.text       = ggplot2::element_text(size = 6.8),
    legend.margin     = ggplot2::margin(2, 4, 2, 4),
    plot.margin       = ggplot2::margin(12, 6, 4, 4)
  )

export_panel_ggplot(p_H, "fig01", "H", width_in = 2.95, height_in = 4.80, dpi = 300L)
rm(list = ls()); gc()
