#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel O (Atomic Panel Script · Round 2/2 MAJOR 6 Fix)
# AUCell's Distribution — 5 Discrete Per-Subtype Vertical 1D KDE Density Columns
#                         (NO horizontal cross-category interpolation) + Leader Lines
# Physical Size : 4.40 x 3.75 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(grid)
})

meta_df <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_metastasis_aucell.tsv"), data.table = FALSE)
mal_ord <- c("APOE+ Malig", "C3+ Malig", "FN1+ Malig", "IGSF1+ Malig", "TM4SF1+ Malig")
meta_mal <- meta_df %>%
  dplyr::filter(epi_subtype %in% mal_ord) %>%
  dplyr::mutate(epi_subtype = factor(epi_subtype, levels = mal_ord))
stopifnot(nrow(meta_mal) > 500, all(is.finite(meta_mal$metastasis_aucell)))

# 5 discrete independent vertical 1D KDE columns (one per subtype; zero cross-category interpolation!)
n_y    <- 140L
y_min  <- min(meta_mal$metastasis_aucell, na.rm = TRUE)
y_max  <- max(meta_mal$metastasis_aucell, na.rm = TRUE)
y_grid <- seq(y_min, y_max, length.out = n_y)
dy     <- (y_max - y_min) / (n_y - 1L)

dens_list <- lapply(seq_along(mal_ord), function(xi) {
  st   <- mal_ord[xi]
  vals <- meta_mal$metastasis_aucell[meta_mal$epi_subtype == st]
  kd   <- stats::density(vals, from = y_min, to = y_max, n = n_y)
  data.frame(x_idx = xi, y = kd$x, density = kd$y, stringsAsFactors = FALSE)
})
dens_df <- dplyr::bind_rows(dens_list)
stopifnot(length(unique(dens_df$x_idx)) == 5L)

q_df <- meta_mal %>%
  dplyr::group_by(epi_subtype) %>%
  dplyr::summarise(
    q00  = min(metastasis_aucell, na.rm = TRUE),
    q25  = stats::quantile(metastasis_aucell, 0.25, na.rm = TRUE),
    q50  = stats::quantile(metastasis_aucell, 0.50, na.rm = TRUE),
    q75  = stats::quantile(metastasis_aucell, 0.75, na.rm = TRUE),
    q100 = max(metastasis_aucell, na.rm = TRUE),
    mn   = mean(metastasis_aucell, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  dplyr::mutate(x_idx = as.numeric(epi_subtype))

# Extend each quantile/mean polyline cleanly to left edge (0.5) and right edge (5.5) of the 5 columns
q_ext <- dplyr::bind_rows(
  dplyr::mutate(q_df[1, ], x_idx = 0.50),
  q_df,
  dplyr::mutate(q_df[nrow(q_df), ], x_idx = 5.50)
)

r_end <- q_df[nrow(q_df), ]
y_rng <- y_max - y_min
q_lbls <- data.frame(
  y_actual = c(r_end$q00, r_end$q25, r_end$q50, r_end$mn, r_end$q75, r_end$q100),
  lbl      = c("0%", "25%", "50%", "mean", "75%", "100%"),
  col      = c("#333333", "#333333", "#111111", "#B01020", "#333333", "#333333"),
  stringsAsFactors = FALSE
)
q_lbls <- q_lbls[order(q_lbls$y_actual), ]
# Enforce minimum vertical label separation (>= 7.5% of y range) while leader lines connect exact y_actual!
q_lbls$y_lbl <- q_lbls$y_actual
min_gap <- y_rng * 0.075
for (i in 2:nrow(q_lbls)) {
  if (q_lbls$y_lbl[i] - q_lbls$y_lbl[i - 1] < min_gap) {
    q_lbls$y_lbl[i] <- q_lbls$y_lbl[i - 1] + min_gap
  }
}
# Pull back if top label went past y_max
if (max(q_lbls$y_lbl) > y_max + y_rng * 0.02) {
  shift_dn <- max(q_lbls$y_lbl) - (y_max + y_rng * 0.01)
  q_lbls$y_lbl <- q_lbls$y_lbl - shift_dn
}

x_expr <- make_subtype_expr(mal_ord, bold_target = "TM4SF1+ Malig")
x_cols <- ifelse(mal_ord == "TM4SF1+ Malig", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)

p_O <- ggplot2::ggplot(dens_df, ggplot2::aes(x = x_idx, y = y, fill = density)) +
  ggplot2::geom_tile(width = 1.0, height = dy * 1.06, colour = NA) +
  ggplot2::geom_vline(xintercept = c(1.5, 2.5, 3.5, 4.5), colour = "#FFFFFF55", linewidth = 0.25) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q00),  inherit.aes = FALSE, linetype = "dashed", colour = "#444444", linewidth = 0.35) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q25),  inherit.aes = FALSE, linetype = "dashed", colour = "#333333", linewidth = 0.40) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q50),  inherit.aes = FALSE, linetype = "dashed", colour = "#111111", linewidth = 0.50) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q75),  inherit.aes = FALSE, linetype = "dashed", colour = "#333333", linewidth = 0.40) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = q100), inherit.aes = FALSE, linetype = "dashed", colour = "#444444", linewidth = 0.35) +
  ggplot2::geom_line(data = q_ext, ggplot2::aes(x = x_idx, y = mn),   inherit.aes = FALSE, linetype = "solid",  colour = "#B01020", linewidth = 0.72) +
  ggplot2::geom_segment(
    data = q_lbls,
    ggplot2::aes(x = 5.50, xend = 5.74, y = y_actual, yend = y_lbl, colour = I(col)),
    inherit.aes = FALSE, linewidth = 0.42
  ) +
  ggplot2::geom_text(
    data = q_lbls,
    ggplot2::aes(x = 5.79, y = y_lbl, label = lbl, colour = I(col)),
    inherit.aes = FALSE, hjust = 0, vjust = 0.5, size = 2.05, fontface = "bold"
  ) +
  ggplot2::annotate("rect", xmin = 0.50, xmax = 5.50, ymin = y_min - y_rng * 0.02, ymax = y_max + y_rng * 0.02,
                    fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.65) +
  ggplot2::scale_fill_gradientn(
    name   = "Density",
    colors = c("#5E4FA2", "#398CBC", "#62B8AA", "#E2F39A", "#F46D43", "#D53E4F")
  ) +
  ggplot2::scale_x_continuous(breaks = seq_along(mal_ord), labels = x_expr, expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(y_min - y_rng * 0.02, y_max + y_rng * 0.02), expand = c(0, 0)) +
  ggplot2::coord_cartesian(xlim = c(0.50, 5.50), clip = "off") +
  ggplot2::labs(title = "AUCell's Distribution", x = NULL, y = "CancerSEA_Metastasis") +
  ggplot2::guides(fill = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.24, "cm"), barheight = grid::unit(1.7, "cm"),
    frame.colour = TOKEN_BORDER_BLACK, frame.linewidth = 0.45
  )) +
  theme_npj_panel(base_size = 8.0, framed = FALSE) +
  ggplot2::theme(
    axis.line         = ggplot2::element_blank(),
    plot.title        = ggplot2::element_text(size = 8.6, face = "bold", hjust = 0.5),
    axis.text.x       = ggplot2::element_text(angle = 36, hjust = 1, size = 7.3, colour = x_cols),
    axis.text.y       = ggplot2::element_text(size = 7.2),
    legend.position   = "right",
    legend.title      = ggplot2::element_text(size = 7.0, face = "bold"),
    legend.text       = ggplot2::element_text(size = 6.3),
    legend.box.margin = ggplot2::margin(l = 34),
    plot.margin       = ggplot2::margin(10, 4, 4, 4)
  )

export_panel_ggplot(p_O, "fig02", "O", width_in = 4.40, height_in = 3.75, dpi = 300L)
rm(list = ls()); gc()
