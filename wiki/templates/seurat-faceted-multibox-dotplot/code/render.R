#!/usr/bin/env Rscript
# ==============================================================================
# Template: seurat-faceted-multibox-dotplot (Iron Law 7 Gold)
# Interface: render-dotplot-long (group, feature, avg_expression, pct_expressed, [target_group])
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
  library(cowplot)
  library(grid)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
data_dir <- get_arg("--data")
out_dir  <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  override <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(override)) if (!is.null(override[[k]])) style[[k]] <- override[[k]]
}

csv_path <- file.path(data_dir, "render-dotplot-long.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
req_cols <- c("group", "feature", "avg_expression", "pct_expressed")
missing_cols <- setdiff(req_cols, colnames(df))
if (length(missing_cols) > 0L) stop("Missing required columns: ", paste(missing_cols, collapse = ", "))

df$group <- as.character(df$group)
df$feature <- as.character(df$feature)
df$avg_expression <- as.numeric(df$avg_expression)
df$pct_expressed <- as.numeric(df$pct_expressed)
stopifnot(nrow(df) > 0L, all(is.finite(df$avg_expression)), all(is.finite(df$pct_expressed)))

has_mod <- ("target_group" %in% colnames(df)) && any(!is.na(df$target_group) & nzchar(trimws(as.character(df$target_group))))
if (has_mod) {
  df$feature_group <- ifelse(is.na(df$target_group) | !nzchar(trimws(as.character(df$target_group))),
                             "Other", as.character(df$target_group))
} else {
  df$feature_group <- "Markers"
}

# Preserve input order of modules, features, and groups
mod_ord  <- unique(df$feature_group)
feat_meta <- df %>%
  dplyr::distinct(feature, .keep_all = TRUE) %>%
  dplyr::mutate(feature_group = factor(feature_group, levels = mod_ord)) %>%
  dplyr::arrange(feature_group)
feat_ord <- feat_meta$feature
grp_ord  <- if (!is.null(style$group_levels) && length(style$group_levels) > 0L) {
  unlist(style$group_levels)
} else {
  unique(df$group)
}

df$group <- factor(df$group, levels = grp_ord)
df$feature <- factor(df$feature, levels = feat_ord)
df$feature_group <- factor(df$feature_group, levels = mod_ord)

# Adaptive color scale limits (never silently clip all-negative or shifted distributions)
v_rng <- range(df$avg_expression, na.rm = TRUE)
if (!is.null(style$col_limits) && length(style$col_limits) == 2L) {
  col_lim <- as.numeric(unlist(style$col_limits))
} else if (v_rng[1] >= -1.0 && v_rng[2] <= 3.0 && v_rng[1] < 0.5 && v_rng[2] > 1.2) {
  col_lim <- c(-0.5, 2.5)
} else if (diff(v_rng) < 1e-8) {
  col_lim <- c(v_rng[1] - 0.5, v_rng[2] + 0.5)
} else {
  q_lo <- as.numeric(stats::quantile(df$avg_expression, 0.02, na.rm = TRUE))
  q_hi <- as.numeric(stats::quantile(df$avg_expression, 0.98, na.rm = TRUE))
  if (abs(q_hi - q_lo) < 1e-6) { q_lo <- v_rng[1]; q_hi <- v_rng[2] }
  col_lim <- c(q_lo, q_hi)
}
col_brks <- scales::pretty_breaks(n = 4)(col_lim)
col_brks <- col_brks[col_brks >= col_lim[1] - 1e-6 & col_brks <= col_lim[2] + 1e-6]
if (length(col_brks) < 2L) col_brks <- seq(col_lim[1], col_lim[2], length.out = 3)
fmt_minus <- function(x) gsub("-", "\u2212", format(round(x, 2), trim = TRUE, scientific = FALSE))

# Adaptive geometry & typography
n_feat <- length(feat_ord)
n_grp  <- length(grp_ord)
max_feat_ch <- max(nchar(feat_ord))
max_grp_ch  <- max(nchar(grp_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.4, min(14.5, 2.0 + n_feat * 0.17 + max_grp_ch * 0.06))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.6, min(10.0, 1.5 + n_grp * 0.28 + max_feat_ch * 0.055))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
x_sz <- max(5.2, min(7.2, 6.8 - max(0, max_feat_ch - 10) * 0.12 - max(0, n_feat - 35) * 0.03))
y_sz <- max(6.2, min(8.4, 7.8 - max(0, max_grp_ch - 14) * 0.08))
dot_max <- max(2.8, min(4.2, 4.0 - max(0, n_feat - 35) * 0.02))

title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

p_main <- ggplot2::ggplot(df, ggplot2::aes(x = feature, y = group, colour = avg_expression, size = pct_expressed)) +
  ggplot2::geom_point(shape = 16, stroke = 0) +
  ggplot2::facet_grid(~feature_group, scales = "free_x", space = "free_x") +
  ggplot2::scale_colour_gradientn(
    name   = "Average Expression",
    colors = c("#FDE725", "#5DC863", "#21908C", "#3B528B", "#2D1E5E"),
    limits = col_lim,
    breaks = col_brks,
    labels = fmt_minus,
    oob    = scales::squish
  ) +
  ggplot2::scale_size_continuous(
    name   = "Percent Expressed",
    range  = c(0.45, dot_max),
    breaks = c(25, 50, 75),
    limits = c(0, max(100, max(df$pct_expressed, na.rm = TRUE)))
  ) +
  ggplot2::guides(
    colour = ggplot2::guide_colorbar(
      order = 1,
      barwidth = grid::unit(2.0, "cm"), barheight = grid::unit(0.24, "cm"),
      title.position = "left", title.vjust = 0.85,
      frame.colour = "#111111", frame.linewidth = 0.45
    ),
    size = ggplot2::guide_legend(
      order = 2,
      title.position = "left", nrow = 1,
      override.aes = list(colour = "#111111")
    )
  ) +
  ggplot2::labs(title = title_txt, x = NULL, y = NULL) +
  ggplot2::theme_bw(base_size = 8.0, base_family = "sans") +
  ggplot2::theme(
    panel.grid        = ggplot2::element_blank(),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.60),
    panel.spacing     = grid::unit(3.4, "pt"),
    strip.background  = ggplot2::element_blank(),
    strip.text        = ggplot2::element_blank(),
    plot.title        = ggplot2::element_text(size = 9.5, face = "bold", colour = "#111111", hjust = 0.5, margin = ggplot2::margin(b = 4)),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.48),
    axis.ticks.length = grid::unit(2.2, "pt"),
    axis.text.x       = ggplot2::element_text(angle = 90, hjust = 1, vjust = 0.5, size = x_sz, face = "italic", colour = "#111111"),
    axis.text.y       = ggplot2::element_text(size = y_sz, face = "italic", colour = "#111111"),
    legend.position   = "top",
    legend.box        = "horizontal",
    legend.key        = ggplot2::element_blank(),
    legend.title      = ggplot2::element_text(size = 7.2, face = "bold", colour = "#111111"),
    legend.text       = ggplot2::element_text(size = 6.6, colour = "#111111"),
    legend.margin     = ggplot2::margin(0, 3, 2, 3),
    plot.margin       = ggplot2::margin(6, 6, 1, 6)
  )

if (has_mod && length(mod_ord) >= 2L) {
  base_pal <- c("#B8D9EA", "#BCE0A8", "#F4C58D", "#F1B3B1", "#D4BFE0", "#C5E2D9", "#F5DF99", "#D8C9B8")
  known_pal <- c(Lymph = "#B8D9EA", Epi = "#BCE0A8", Myel = "#F4C58D", Fib = "#F1B3B1", Endo = "#D4BFE0")
  mod_pal <- setNames(rep(base_pal, length.out = length(mod_ord)), mod_ord)
  for (nm in intersect(names(known_pal), mod_ord)) mod_pal[[nm]] <- known_pal[[nm]]

  bar_df <- data.frame(
    feature       = factor(feat_meta$feature, levels = feat_ord),
    feature_group = factor(feat_meta$feature_group, levels = mod_ord),
    y             = "Defining\ngenes of:",
    fill_col      = unname(mod_pal[as.character(feat_meta$feature_group)]),
    stringsAsFactors = FALSE
  )
  lbl_bar_df <- bar_df %>%
    dplyr::group_by(feature_group) %>%
    dplyr::summarise(xmid = (dplyr::n() + 1) / 2, y = "Defining\ngenes of:", label = as.character(dplyr::first(feature_group)), .groups = "drop")
  mod_lbl_sz <- max(1.9, min(2.55, 2.55 - max(0, max(nchar(mod_ord)) - 8) * 0.06))

  p_bar <- ggplot2::ggplot(bar_df, ggplot2::aes(x = feature, y = y)) +
    ggplot2::geom_tile(ggplot2::aes(fill = I(fill_col)), width = 1.02, height = 0.86, colour = NA) +
    ggplot2::geom_text(
      data = lbl_bar_df, ggplot2::aes(x = xmid, y = y, label = label),
      inherit.aes = FALSE, size = mod_lbl_sz, fontface = "bold", colour = "#111111"
    ) +
    ggplot2::facet_grid(~feature_group, scales = "free_x", space = "free_x") +
    ggplot2::scale_x_discrete(expand = c(0, 0)) +
    ggplot2::theme_void(base_size = 7.4, base_family = "sans") +
    ggplot2::theme(
      panel.spacing    = grid::unit(3.4, "pt"),
      strip.background = ggplot2::element_blank(),
      strip.text       = ggplot2::element_blank(),
      axis.text.y      = ggplot2::element_text(size = 6.2, colour = "#111111", hjust = 1, lineheight = 0.90, margin = ggplot2::margin(r = 4)),
      plot.margin      = ggplot2::margin(0, 6, 4, 6)
    )
  p_final <- cowplot::plot_grid(p_main, p_bar, ncol = 1, align = "v", axis = "lr", rel_heights = c(0.87, 0.13))
} else {
  p_final <- p_main
}

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
