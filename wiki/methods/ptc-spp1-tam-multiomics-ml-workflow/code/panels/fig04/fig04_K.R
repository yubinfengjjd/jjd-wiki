#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel K (Atomic Panel Script · 1:1 ORIG Fig 4K Visual)
# SpaGene SPP1-CD44 Spatial Interaction on PTC_4:
# Pure Black Canvas (#000000) + Medium Grey Tissue (#7D7D7D) + Vivid Crimson Hotspots
# Physical Size : 3.65 x 3.55 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(grid)
})

sg_ptc4 <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spagene_spp1_cd44_ptc4.tsv"), data.table = FALSE)
stopifnot(nrow(sg_ptc4) > 1000, all(is.finite(sg_ptc4$SPP1_CD44_activity)))

sg_ptc4 <- sg_ptc4 %>% dplyr::arrange(SPP1_CD44_activity)
sg_zero <- sg_ptc4 %>% dplyr::filter(SPP1_CD44_activity <= 0)
sg_pos  <- sg_ptc4 %>% dplyr::filter(SPP1_CD44_activity > 0)
q99_sg  <- as.numeric(stats::quantile(sg_pos$SPP1_CD44_activity, 0.99, na.rm = TRUE))
q99_all <- as.numeric(stats::quantile(sg_ptc4$SPP1_CD44_activity, 0.99, na.rm = TRUE))
max_sg  <- max(sg_pos$SPP1_CD44_activity, na.rm = TRUE)
sg_pos$act_cap <- pmin(sg_pos$SPP1_CD44_activity, q99_sg)
ge_sym <- intToUtf8(0x2265L)

# Pure black canvas + medium grey tissue spots + vivid scarlet-crimson hotspots matching ORIG Fig 4K!
p_K <- ggplot2::ggplot() +
  ggplot2::geom_point(
    data = sg_zero, ggplot2::aes(x = hires_col, y = -hires_row),
    colour = "#7D7D7D", size = 1.55, shape = 16, stroke = 0
  ) +
  ggplot2::geom_point(
    data = sg_pos, ggplot2::aes(x = hires_col, y = -hires_row, colour = act_cap),
    size = 1.72, shape = 16, stroke = 0
  ) +
  ggplot2::scale_colour_gradientn(
    colors = c("#D6A9A7", "#F0544F", "#E01A1A", "#9E0B0F"),
    limits = c(0, q99_sg),
    breaks = c(0, round(q99_sg * 0.33, 1), round(q99_sg * 0.67, 1), q99_sg),
    labels = c("0.0", sprintf("%.1f", q99_sg * 0.33), sprintf("%.1f", q99_sg * 0.67), sprintf("%s%.2f", ge_sym, q99_sg)),
    name   = "SPP1-CD44"
  ) +
  ggplot2::coord_fixed(
    xlim = range(sg_ptc4$hires_col, na.rm = TRUE),
    ylim = range(-sg_ptc4$hires_row, na.rm = TRUE)
  ) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.24, "cm"), barheight = grid::unit(2.1, "cm"),
    frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.40
  )) +
  ggplot2::theme_void(base_size = 7.2, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "#000000", colour = "#222222", linewidth = 0.60),
    legend.position  = "left",
    legend.title     = ggplot2::element_text(size = 6.8, face = "bold", colour = TOKEN_INK_PRIMARY),
    legend.text      = ggplot2::element_text(size = 5.8, colour = TOKEN_INK_PRIMARY),
    legend.margin    = ggplot2::margin(0, 3, 0, 2),
    plot.margin      = ggplot2::margin(14, 6, 4, 2)
  )

export_panel_ggplot(p_K, "fig04", "K", width_in = 3.65, height_in = 3.55, dpi = 300L)
rm(list = ls()); gc()
