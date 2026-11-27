#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel H (Atomic Panel Script)
# 3x4 Pure-Black High-Contrast Spatial Pathway Maps (Inferno/Magma)
# Physical Size : 10.75 x 8.90 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(grid)
})

sp_path <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_spatial_pathways.tsv"), data.table = FALSE)
stopifnot(nrow(sp_path) > 5000, all(is.finite(sp_path$CancerSEA_Hypoxia)),
          all(is.finite(sp_path$Stem_Cell_Markers)), all(is.finite(sp_path$Hallmark_TNFA_NFKB)))

en_dash <- intToUtf8(0x2013L)
min_sym <- intToUtf8(0x2212L)

fmt_num <- function(x) {
  if (x < -1e-9) paste0(min_sym, sprintf("%.2f", abs(x))) else sprintf("%.2f", abs(x))
}

make_path_row <- function(col_name, title_txt) {
  raw_v <- sp_path[[col_name]]
  r_min <- min(raw_v, na.rm = TRUE)
  r_max <- max(raw_v, na.rm = TRUE)
  q02   <- as.numeric(stats::quantile(raw_v, 0.02, na.rm = TRUE))
  q98   <- as.numeric(stats::quantile(raw_v, 0.98, na.rm = TRUE))
  hdr_full <- title_txt

  plots4 <- lapply(seq_len(4), function(i) {
    sid <- W3_SLICE_META$sample_id[i]
    sub <- sp_path %>%
      dplyr::filter(sample_id == sid) %>%
      dplyr::mutate(val = pmin(pmax(.data[[col_name]], q02), q98))
    xr <- range(sub$hires_col, na.rm = TRUE)
    yr <- range(-sub$hires_row, na.rm = TRUE)

    p <- ggplot2::ggplot(sub, ggplot2::aes(x = hires_col, y = -hires_row, colour = val)) +
      ggplot2::geom_point(size = 1.38, shape = 16, stroke = 0) +
      ggplot2::scale_colour_gradientn(
        colors = c("#0E0827", "#380957", "#7A1F5C", "#C94A4A", "#F6B042", "#FCFFA4"),
        limits = c(q02, q98),
        breaks = seq(q02, q98, length.out = 4),
        labels = function(z) vapply(z, fmt_num, character(1)),
        name   = NULL
      ) +
      ggplot2::coord_fixed(xlim = xr, ylim = yr) +
      ggplot2::guides(colour = ggplot2::guide_colorbar(
        barwidth = grid::unit(0.26, "cm"), barheight = grid::unit(2.6, "cm"),
        frame.colour = "#CCCCCC", frame.linewidth = 0.35, ticks.colour = "white"
      )) +
      ggplot2::theme_void(base_size = 7.0, base_family = TOKEN_FONT_FAMILY) +
      ggplot2::theme(
        plot.background  = ggplot2::element_rect(fill = "#000000", colour = NA),
        panel.background = ggplot2::element_rect(fill = "#000000", colour = "#FFFFFF", linewidth = 0.55),
        legend.position  = if (i == 4L) "right" else "none",
        legend.text      = ggplot2::element_text(size = 6.2, colour = "white"),
        legend.margin    = ggplot2::margin(0, 4, 0, 2),
        plot.margin      = ggplot2::margin(2, 3, 3, 3)
      )
    if (sid == "PTC_4") {
      hi4 <- dplyr::filter(sub, val >= stats::quantile(val, 0.78, na.rm = TRUE))
      p <- p + ggplot2::stat_ellipse(
        data = hi4, level = 0.65, linetype = "dashed", colour = "white", linewidth = 0.50
      )
    }
    p
  })

  p_hdr <- ggplot2::ggplot() +
    ggplot2::annotate("text", x = 0.01, y = 0.5, label = hdr_full, hjust = 0, vjust = 0.5,
                      size = 2.75, fontface = "bold", colour = "white") +
    ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::theme_void() +
    ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "#000000", colour = NA),
      plot.margin     = ggplot2::margin(3, 4, 1, 4)
    )

  row_plots <- cowplot::plot_grid(plotlist = plots4, nrow = 1, rel_widths = c(1, 1, 1, 1.24))
  cowplot::plot_grid(p_hdr, row_plots, ncol = 1, rel_heights = c(0.11, 0.89)) +
    ggplot2::theme(plot.background = ggplot2::element_rect(fill = "#000000", colour = NA))
}

alpha_ch <- intToUtf8(0x03B1L)
kappa_ch <- intToUtf8(0x03BAL)

p_black <- cowplot::plot_grid(
  make_path_row("CancerSEA_Hypoxia", "CancerSEA - Hypoxia"),
  make_path_row("Stem_Cell_Markers", "Stem Cell Markers (EPCAM / CAV1 / CD44)"),
  make_path_row("Hallmark_TNFA_NFKB", paste0("Hallmark - TNF", alpha_ch, " Signaling via NF-", kappa_ch, "B")),
  ncol = 1, rel_heights = c(1, 1, 1)
) + ggplot2::theme(plot.background = ggplot2::element_rect(fill = "#000000", colour = NA))

# Clean white left gutter so black bold panel tag 'H' sits crisply outside black canvas!
p_H <- cowplot::plot_grid(NULL, p_black, nrow = 1, rel_widths = c(0.026, 0.974)) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

export_panel_ggplot(p_H, "fig04", "H", width_in = 10.75, height_in = 8.90, dpi = 300L)
rm(list = ls()); gc()
