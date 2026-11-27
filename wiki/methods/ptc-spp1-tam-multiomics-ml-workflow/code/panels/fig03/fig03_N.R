#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel N (Atomic Panel Script · Iron Law 6 1:1 Topology)
# 13 Immune-Function Grouped Boxplots: Open Classic Axes, Subtle HGrid + VSep,
# Borderless Colored Boxes + Thin Dark Whiskers + Bold Black Median, Zero Outliers
# Physical Size : 6.45 x 4.60 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(grid)
})

imm <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_immune_functions.tsv"), data.table = FALSE)
stopifnot(nrow(imm) > 1000, all(is.finite(imm$score)))

# Exact ORIG Fig 3N 4-subtype order & eyedropper palette
mac_ord <- c("SPP1+ TAM", "APOC1+ TAM", "C1Q+ TAM", "Cycling Mye")
pal_n4  <- c(
  "SPP1+ TAM"   = "#2E5F95",
  "APOC1+ TAM"  = "#9DD17A",
  "C1Q+ TAM"    = "#D64E3C",
  "Cycling Mye" = "#7EB0D5"
)

sig_ord <- unique(imm$signature)
imm <- imm %>%
  dplyr::mutate(
    mye_subtype = factor(mye_subtype, levels = mac_ord),
    sig_f       = factor(signature, levels = sig_ord)
  )

leg_expr <- make_subtype_expr(mac_ord)

p_N <- ggplot2::ggplot(imm, ggplot2::aes(x = sig_f, y = score, fill = mye_subtype)) +
  ggplot2::geom_vline(
    xintercept = seq(1.5, length(sig_ord) - 0.5, by = 1),
    colour = "#D5D8DD", linewidth = 0.35
  ) +
  ggplot2::geom_boxplot(
    position          = ggplot2::position_dodge(0.76),
    width             = 0.64,
    outliers          = FALSE,
    box.colour        = NA,
    whisker.colour    = "#222222",
    whisker.linewidth = 0.36,
    median.colour     = "#111111",
    median.linewidth  = 0.85,
    staplewidth       = 0,
    key_glyph         = "rect"
  ) +
  ggplot2::scale_fill_manual(values = pal_n4, labels = leg_expr, name = NULL) +
  ggplot2::scale_x_discrete(labels = function(x) gsub("_", " ", x, fixed = TRUE)) +
  ggplot2::scale_y_continuous(
    limits = c(0, 1.02),
    breaks = seq(0, 1, by = 0.25),
    labels = sprintf("%.2f", seq(0, 1, by = 0.25)),
    expand = c(0.01, 0)
  ) +
  ggplot2::guides(fill = ggplot2::guide_legend(
    nrow = 1,
    override.aes = list(colour = NA, linewidth = 0)
  )) +
  ggplot2::labs(
    x = NULL, y = "Immune Function Scores (UCell)"
  ) +
  ggplot2::theme_classic(base_size = 8.4, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.grid.major.y = ggplot2::element_line(colour = "#E5E7EB", linewidth = 0.35),
    panel.grid.major.x = ggplot2::element_blank(),
    panel.grid.minor  = ggplot2::element_blank(),
    axis.line         = ggplot2::element_line(colour = "#222222", linewidth = 0.55),
    axis.ticks        = ggplot2::element_line(colour = "#222222", linewidth = 0.45),
    axis.ticks.length = grid::unit(2.4, "pt"),
    axis.text.x       = ggplot2::element_text(angle = 42, hjust = 1, size = 7.6, colour = "#111111"),
    axis.text.y       = ggplot2::element_text(size = 7.6, colour = "#111111"),
    axis.title.y      = ggplot2::element_text(size = 8.4, colour = "#111111"),
    legend.position   = "top",
    legend.key        = ggplot2::element_blank(),
    legend.key.width  = grid::unit(14, "pt"),
    legend.key.height = grid::unit(7, "pt"),
    legend.text       = ggplot2::element_text(size = 7.8, colour = "#111111"),
    legend.margin     = ggplot2::margin(0, 0, 2, 0),
    plot.margin       = ggplot2::margin(6, 6, 6, 4)
  )

export_panel_ggplot(p_N, "fig03", "N", width_in = 6.45, height_in = 4.60, dpi = 300L)
rm(list = ls()); gc()
