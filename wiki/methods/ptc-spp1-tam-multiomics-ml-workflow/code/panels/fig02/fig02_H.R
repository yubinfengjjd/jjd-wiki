#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel H (Atomic Panel Script · Round 2/2 BLOCKER 3 Fix)
# Native Package: tidydr::theme_dr (L2) — Independent Algorithm Colorbars
#                 (nTFCs: AddModuleScore; MP8: UCell) + External C01/C02/C05/C08 Leader Labels
# Physical Size : 3.25 x 4.20 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(patchwork)
  library(grid)
})

ts <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_tsne_cells.tsv"), data.table = FALSE)
stopifnot(nrow(ts) > 500, all(is.finite(ts$benign_score)), all(is.finite(ts$mp8_ucell)))

min_sym <- intToUtf8(0x2212L)
en_dash <- intToUtf8(0x2013L)

make_feat <- function(col_name, title_txt, alg_label, ticks_digits = 1L, add_ellipses = FALSE) {
  d <- ts[order(ts[[col_name]]), ]
  raw_v <- d[[col_name]]
  r_min <- min(raw_v, na.rm = TRUE)
  r_max <- max(raw_v, na.rm = TRUE)
  q02   <- as.numeric(stats::quantile(raw_v, 0.02, na.rm = TRUE))
  q98   <- as.numeric(stats::quantile(raw_v, 0.98, na.rm = TRUE))
  d$v_cap <- pmin(pmax(raw_v, q02), q98)

  leg_title <- alg_label

  bks <- c(q02, (q02 + q98) / 2, q98)
  fmt <- paste0("%.", ticks_digits, "f")
  bk_lbls <- vapply(bks, function(x) {
    if (x < -1e-9) paste0(min_sym, sprintf(fmt, abs(x))) else sprintf(fmt, abs(x))
  }, character(1))

  p <- ggplot2::ggplot(d, ggplot2::aes(x = tsne_1, y = tsne_2, colour = v_cap)) +
    ggplot2::geom_point(size = 0.58, shape = 16, stroke = 0, alpha = 0.90) +
    ggplot2::scale_colour_gradientn(
      colors = c("#ECECEC", "#E0A3A3", "#C2595E", "#8E1B28"),
      limits = c(q02, q98),
      breaks = bks,
      labels = bk_lbls,
      name   = leg_title
    ) +
    ggplot2::labs(title = title_txt, x = "tSNE_1", y = "tSNE_2") +
    ggplot2::guides(colour = ggplot2::guide_colorbar(
      barwidth = grid::unit(0.22, "cm"), barheight = grid::unit(1.35, "cm"),
      frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.4
    )) +
    tidydr::theme_dr(
      xlength = 0.24, ylength = 0.24,
      arrow = grid::arrow(length = grid::unit(0.06, "inches"), type = "closed")
    ) +
    ggplot2::theme(
      panel.grid       = ggplot2::element_blank(),
      plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      plot.title       = ggplot2::element_text(size = 8.2, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.42, margin = ggplot2::margin(b = 1)),
      axis.title       = ggplot2::element_text(size = 6.8, colour = TOKEN_INK_PRIMARY),
      legend.position  = "right",
      legend.title     = ggplot2::element_text(size = 5.4, face = "bold", lineheight = 1.02, colour = TOKEN_INK_PRIMARY),
      legend.text      = ggplot2::element_text(size = 5.6, colour = TOKEN_INK_PRIMARY),
      legend.margin    = ggplot2::margin(0, 1, 0, 0),
      plot.margin      = ggplot2::margin(6, 2, 2, 4)
    )

  if (add_ellipses) {
    hi_cl   <- c("C01", "C02", "C05", "C08")
    ell_col <- c("C01" = "#297D96", "C02" = "#4D8E2E", "C05" = "#C26018", "C08" = "#7C6730")
    # External whitespace coordinates + leader endpoints pointing cleanly to each ellipse boundary
    ext_cfg <- data.frame(
      cc   = c("C08", "C05", "C02", "C01"),
      lx   = c(-42.0, -47.0, -45.5,   4.5),
      ly   = c( 21.5,   4.5, -19.5, -23.5),
      tx   = c(-28.0, -37.2, -31.5,  -1.8),
      ty   = c( 15.0,   1.0, -12.0, -10.8),
      hj   = c(  1.0,   1.0,   1.0,   0.0),
      stringsAsFactors = FALSE
    )
    for (cc in hi_cl) {
      sub <- d %>% dplyr::filter(epi_cluster == cc)
      if (nrow(sub) >= 15) {
        p <- p + ggplot2::stat_ellipse(
          data = sub, ggplot2::aes(x = tsne_1, y = tsne_2),
          inherit.aes = FALSE, level = 0.72, linetype = "dashed",
          colour = ell_col[[cc]], linewidth = 0.55
        )
        r <- ext_cfg[ext_cfg$cc == cc, ]
        p <- p +
          ggplot2::annotate(
            "segment", x = r$lx + ifelse(r$hj == 1.0, 1.4, -1.0), xend = r$tx,
            y = r$ly + ifelse(r$hj == 0.0, 1.8, 0), yend = r$ty,
            colour = ell_col[[cc]], linewidth = 0.48
          ) +
          ggplot2::annotate(
            "text", x = r$lx, y = r$ly, label = cc,
            hjust = r$hj, vjust = 0.5, size = 2.35, fontface = "bold", colour = ell_col[[cc]]
          )
      }
    }
    p <- p + ggplot2::coord_cartesian(xlim = c(-56, 42), ylim = c(-26, 25), clip = "off")
  } else {
    p <- p + ggplot2::coord_cartesian(xlim = c(-44, 42), ylim = c(-26, 25))
  }
  p
}

p_top <- make_feat("benign_score", "nTFCs", "AddModuleScore", ticks_digits = 1L, add_ellipses = FALSE)
p_bot <- make_feat("mp8_ucell",    "MP8",   "UCell score",    ticks_digits = 2L, add_ellipses = TRUE)

p_H <- p_top / p_bot
export_panel_ggplot(p_H, "fig02", "H", width_in = 3.25, height_in = 4.20, dpi = 300L)
rm(list = ls()); gc()
