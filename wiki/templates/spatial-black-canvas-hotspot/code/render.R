#!/usr/bin/env Rscript
# ==============================================================================
# Template: spatial-black-canvas-hotspot (Iron Law 7 Gold)
# Interface: render-cell-feature-values (cell, feature, value, group, feature_order, group_order, [x, y])
# Pure black #000000 canvas + medium-grey zero tissue silhouette + scarlet-crimson or inferno hotspots
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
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

csv_path <- file.path(data_dir, "render-cell-feature-values.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cell", "feature", "value", "group", "feature_order", "group_order") %in% colnames(df)))

df$cell    <- as.character(df$cell)
df$feature <- as.character(df$feature)
df$group   <- as.character(df$group)
df$value   <- as.numeric(df$value)
df <- df[is.finite(df$value), , drop = FALSE]
stopifnot(nrow(df) >= 5L)

# Spatial coordinates: use x/y if present, else deterministic hex/grid tissue coordinates per group
if (all(c("x", "y") %in% colnames(df)) && all(is.finite(as.numeric(df$x))) && all(is.finite(as.numeric(df$y)))) {
  df$sx <- as.numeric(df$x)
  df$sy <- as.numeric(df$y)
} else {
  df <- df %>%
    dplyr::group_by(feature, group) %>%
    dplyr::mutate(
      .idx = dplyr::row_number() - 1L,
      .nc  = ceiling(sqrt(dplyr::n())),
      sx   = (.idx %% .nc),
      sy   = -floor(.idx / .nc)
    ) %>%
    dplyr::ungroup()
}

feat_ord <- df %>% dplyr::distinct(feature, feature_order) %>% dplyr::arrange(feature_order) %>% dplyr::pull(feature)
grp_ord  <- df %>% dplyr::distinct(group, group_order) %>% dplyr::arrange(group_order) %>% dplyr::pull(group)
df$feature_f <- factor(df$feature, levels = feat_ord)
df$group_f   <- factor(df$group, levels = grp_ord)

nf <- length(feat_ord); ng <- length(grp_ord)
pal_mode <- if (!is.null(style$palette) && nzchar(as.character(style$palette))) {
  tolower(as.character(style$palette))
} else if (nf == 1L && ng == 1L) {
  "scarlet"
} else {
  "inferno"
}

# Robust positive-spot q99 saturation (handles 90%+ sparse zero-value tissue spots cleanly!)
pos_vals <- df$value[df$value > 0]
if (length(pos_vals) >= 5L) {
  q99 <- as.numeric(stats::quantile(pos_vals, 0.99, na.rm = TRUE))
} else {
  q99 <- max(df$value, na.rm = TRUE)
}
if (!is.finite(q99) || q99 <= 0) q99 <- 1.0
df$val_cap <- pmin(pmax(df$value, 0), q99)

ge_sym <- "\u2265"
brks <- c(0, round(q99 * 0.33, 2), round(q99 * 0.67, 2), q99)
lbls <- c("0.0", sprintf("%.1f", q99 * 0.33), sprintf("%.1f", q99 * 0.67), sprintf("%s%.2f", ge_sym, q99))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.2, min(12.0, 1.2 + ng * 3.2))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.8, min(10.0, 0.8 + nf * 3.1))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
pt_sz <- max(0.85, min(2.2, 1.75 - log10(max(100, nrow(df) / (nf * ng))) * 0.15))

bg_df  <- dplyr::filter(df, value <= 0)
pos_df <- dplyr::filter(df, value > 0) %>% dplyr::arrange(val_cap)

grad_cols <- if (pal_mode == "inferno") {
  c("#2B114D", "#7A1F5C", "#C94A4A", "#F6B042", "#FCFFA4")
} else {
  c("#968080", "#D97575", "#E53935", "#B71C1C")
}

leg_title <- if (nf == 1L) feat_ord[1] else "Activity"
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

p <- ggplot2::ggplot() +
  { if (nrow(bg_df) > 0L) ggplot2::geom_point(
      data = bg_df, ggplot2::aes(x = sx, y = sy),
      colour = "#6E6E6E", size = pt_sz, shape = 16, stroke = 0
    ) else NULL } +
  ggplot2::geom_point(
    data = pos_df, ggplot2::aes(x = sx, y = sy, colour = val_cap),
    size = pt_sz * 1.12, shape = 16, stroke = 0
  ) +
  ggplot2::scale_colour_gradientn(
    colors = grad_cols,
    limits = c(0, q99),
    breaks = brks,
    labels = lbls,
    name   = leg_title
  ) +
  { if (nf > 1L || ng > 1L) ggplot2::facet_grid(feature_f ~ group_f, scales = "free") else NULL } +
  ggplot2::coord_fixed() +
  ggplot2::guides(colour = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.28, "cm"), barheight = grid::unit(2.4, "cm"),
    frame.colour = "#CCCCCC", frame.linewidth = 0.40, ticks.colour = "#FFFFFF"
  )) +
  ggplot2::labs(title = title_txt) +
  ggplot2::theme_void(base_size = 8.2, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "#000000", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "#000000", colour = "#FFFFFF", linewidth = 0.55),
    panel.spacing     = grid::unit(4, "pt"),
    strip.background  = ggplot2::element_rect(fill = "#000000", colour = NA),
    strip.text        = ggplot2::element_text(size = 8.6, face = "bold", colour = "#FFFFFF", margin = ggplot2::margin(3, 3, 3, 3)),
    plot.title        = ggplot2::element_text(size = 9.4, face = "bold", colour = "#FFFFFF", hjust = 0.5, margin = ggplot2::margin(b = 4)),
    legend.position   = "right",
    legend.title      = ggplot2::element_text(size = 7.6, face = "bold", colour = "#FFFFFF"),
    legend.text       = ggplot2::element_text(size = 6.8, colour = "#FFFFFF"),
    legend.margin     = ggplot2::margin(0, 6, 0, 4),
    plot.margin       = ggplot2::margin(8, 8, 8, 8)
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "#000000")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "#000000")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "#000000")
