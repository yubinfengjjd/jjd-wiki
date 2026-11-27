#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel J (Atomic Panel Script)
# 2 Stacked Zoomed PTC_4 (LN+) H&E Proximity Insets with Yellow/Black Spots & White Arrows
# Physical Size : 3.65 x 5.55 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(dplyr)
  library(ggplot2)
  library(cowplot)
  library(png)
  library(grid)
})

sp_spots <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_spots.tsv"), data.table = FALSE)
nn_ptc4  <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_nn_pairs_ptc4.tsv"), data.table = FALSE)

sp4 <- sp_spots %>% dplyr::filter(sample_id == "PTC_4")
stopifnot(nrow(sp4) > 1000, nrow(nn_ptc4) > 50)

# Load full-resolution PTC_4 H&E PNG (step = 1) for crisp zoomed histological detail
he4 <- w3_load_he_raster("GSM7980867", step = 2L)

sx4 <- stats::median(sp4$hires_col / sp4$imagecol, na.rm = TRUE)
sy4 <- stats::median(sp4$hires_row / sp4$imagerow, na.rm = TRUE)

pairs4 <- nn_ptc4 %>%
  dplyr::mutate(
    x0 = malig_x * sx4, y0 = -malig_y * sy4,
    x1 = tam_x * sx4,   y1 = -tam_y * sy4
  )

# Deterministically locate the 2 richest co-enrichment sub-regions of PTC_4 via 2-means
co_both <- sp4 %>% dplyr::filter(is_coenriched_same_spot == TRUE | is_coenriched_same_spot == "TRUE")
set.seed(42)
km2 <- stats::kmeans(co_both[, c("hires_col", "hires_row")], centers = 2)
ctrs <- as.data.frame(km2$centers)
ctrs <- ctrs[order(ctrs$hires_row), ]

tam_pts <- sp4 %>% dplyr::filter(is_SPP1TAM_spot == TRUE | is_SPP1TAM_spot == "TRUE")
mal_pts <- sp4 %>% dplyr::filter(is_TM4SF1Malig_spot == TRUE | is_TM4SF1Malig_spot == "TRUE")

make_zoom_inset <- function(cx, cy_pos, half_w = 225, tag_txt = NULL) {
  xl <- c(max(0, cx - half_w), min(he4$w, cx + half_w))
  yl <- c(max(-he4$h, -cy_pos - half_w), min(0, -cy_pos + half_w))
  p_sub <- pairs4 %>%
    dplyr::filter(x0 >= xl[1], x0 <= xl[2], y0 >= yl[1], y0 <= yl[2],
                  x1 >= xl[1], x1 <= xl[2], y1 >= yl[1], y1 <= yl[2])
  # Show crisp white arrows on a well-spaced representative subset + thin white lines on all local NN pairs
  if (nrow(p_sub) > 120) {
    set.seed(42)
    p_arr <- p_sub[sample(seq_len(nrow(p_sub)), 36), ]
  } else {
    p_arr <- p_sub
  }
  t_sub <- tam_pts %>% dplyr::filter(hires_col >= xl[1], hires_col <= xl[2], -hires_row >= yl[1], -hires_row <= yl[2])
  m_sub <- mal_pts %>% dplyr::filter(hires_col >= xl[1], hires_col <= xl[2], -hires_row >= yl[1], -hires_row <= yl[2])

  ggplot2::ggplot() +
    ggplot2::annotation_raster(he4$raster, xmin = 0, xmax = he4$w, ymin = -he4$h, ymax = 0) +
    ggplot2::geom_segment(
      data = p_sub, ggplot2::aes(x = x0, y = y0, xend = x1, yend = y1),
      colour = "white", linewidth = 0.28, alpha = 0.72
    ) +
    ggplot2::geom_segment(
      data = p_arr, ggplot2::aes(x = x0, y = y0, xend = x1, yend = y1),
      colour = "white", linewidth = 0.42, alpha = 0.92,
      arrow = grid::arrow(length = grid::unit(1.2, "mm"), type = "closed")
    ) +
    ggplot2::geom_point(
      data = m_sub, ggplot2::aes(x = hires_col, y = -hires_row),
      shape = 21, fill = "#111111", colour = "white", stroke = 0.30, size = 2.05, alpha = 0.96
    ) +
    ggplot2::geom_point(
      data = t_sub, ggplot2::aes(x = hires_col, y = -hires_row),
      shape = 21, fill = "#F5D01A", colour = "#222222", stroke = 0.30, size = 2.05, alpha = 0.96
    ) +
    ggplot2::coord_fixed(xlim = xl, ylim = yl, expand = FALSE) +
    ggplot2::theme_void() +
    ggplot2::theme(
      panel.border = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.75),
      plot.margin  = ggplot2::margin(2, 4, 2, 2)
    )
}

p_z1 <- make_zoom_inset(ctrs$hires_col[1], ctrs$hires_row[1], half_w = 225)
p_z2 <- make_zoom_inset(ctrs$hires_col[2], ctrs$hires_row[2], half_w = 225)

# Top horizontal legend (yellow SPP1+TAM & black TM4SF1+Malig circles matching ORIG Fig 4J!)
leg_df <- data.frame(
  x = c(0.16, 0.54),
  fill_c = c("#F5D01A", "#111111"),
  expr = c('bold("SPP1"^"+"*"TAM")', 'bold("TM4SF1"^"+"*"Malig")'),
  stringsAsFactors = FALSE
)
mu_sym <- intToUtf8(0x03BCL)
p_top_leg <- ggplot2::ggplot(leg_df) +
  ggplot2::geom_point(ggplot2::aes(x = x, y = 0.50, fill = I(fill_c)), shape = 21, size = 2.8, colour = "#222222", stroke = 0.4) +
  ggplot2::geom_text(ggplot2::aes(x = x + 0.045, y = 0.50, label = expr), parse = TRUE, hjust = 0, size = 2.55, colour = TOKEN_INK_PRIMARY) +
  ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(4, 2, 0, 14))

# Left/Bottom outer Spot Y/X Position L-bracket (Visium 55 um spot coordinates, not single-cell)
p_insets <- cowplot::plot_grid(p_z1, p_z2, ncol = 1, rel_heights = c(1, 1))
p_body <- cowplot::ggdraw() +
  cowplot::draw_plot(p_insets, x = 0.11, y = 0.08, width = 0.87, height = 0.91) +
  cowplot::draw_line(x = c(0.085, 0.085, 0.96), y = c(0.56, 0.06, 0.06), colour = "#111111", size = 0.65) +
  cowplot::draw_label("Spot Y Position", x = 0.042, y = 0.34, angle = 90, size = 7.2, fontfamily = TOKEN_FONT_FAMILY, colour = TOKEN_INK_PRIMARY) +
  cowplot::draw_label(paste0("Spot X Position (Visium 55 ", mu_sym, "m)"), x = 0.54, y = 0.028, size = 7.0, fontfamily = TOKEN_FONT_FAMILY, colour = TOKEN_INK_PRIMARY)

p_J <- cowplot::plot_grid(p_top_leg, p_body, ncol = 1, rel_heights = c(0.09, 0.91)) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

export_panel_ggplot(p_J, "fig04", "J", width_in = 3.65, height_in = 5.55, dpi = 300L)
rm(list = ls()); gc()
