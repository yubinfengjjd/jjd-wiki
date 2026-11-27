#!/usr/bin/env Rscript
# ==============================================================================
# Template: split-half-violin-pointrange (Iron Law 7 Gold · Pure Canvas)
# Interface: render-grouped-values (celltype = feature, group = 2 conditions, value)
# Native gghalves::geom_half_violin seamless split halves + offset black mean±SD + top delta-median
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(gghalves)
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

csv_path <- file.path(data_dir, "render-grouped-values.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("celltype", "group", "value") %in% colnames(df)))
df$feature <- as.character(df$celltype)
df$cond    <- as.character(df$group)
df$value   <- as.numeric(df$value)
df <- df[is.finite(df$value), , drop = FALSE]

cond_lvls <- if (!is.null(style$group_levels) && length(style$group_levels) == 2L) {
  unlist(style$group_levels)
} else {
  unique(df$cond)
}
if (length(cond_lvls) != 2L) stop("split-half-violin-pointrange requires exactly 2 unique values in 'group', got: ", length(cond_lvls))
feat_lvls <- if (!is.null(style$feature_levels) && length(style$feature_levels) > 0L) {
  unlist(style$feature_levels)
} else {
  unique(df$feature)
}

df$feature <- factor(df$feature, levels = feat_lvls)
df$cond    <- factor(df$cond, levels = cond_lvls)
df$x_num   <- as.numeric(df$feature)

# Safe zero-variance jitter ONLY for half-violin KDE
v_span <- diff(range(df$value, na.rm = TRUE))
eps <- if (is.finite(v_span) && v_span > 0) v_span * 1e-4 else 1e-4
vln_df <- df %>%
  dplyr::group_by(feature, cond) %>%
  dplyr::mutate(
    is_const = (stats::sd(value, na.rm = TRUE) < 1e-10) | is.na(stats::sd(value, na.rm = TRUE)),
    val_kde  = ifelse(is_const, value + seq(-eps, eps, length.out = dplyr::n()), value)
  ) %>%
  dplyr::ungroup()

left_df  <- dplyr::filter(vln_df, cond == cond_lvls[1])
right_df <- dplyr::filter(vln_df, cond == cond_lvls[2])

sum_df <- df %>%
  dplyr::group_by(feature, x_num, cond) %>%
  dplyr::summarise(
    med = stats::median(value, na.rm = TRUE),
    mn  = mean(value, na.rm = TRUE),
    sd  = ifelse(is.na(stats::sd(value, na.rm = TRUE)), 0, stats::sd(value, na.rm = TRUE)),
    .groups = "drop"
  ) %>%
  dplyr::mutate(x_pos = ifelse(cond == cond_lvls[1], x_num - 0.065, x_num + 0.065))

delta_df <- sum_df %>%
  dplyr::group_by(feature, x_num) %>%
  dplyr::summarise(
    d_med = med[cond == cond_lvls[2]][1] - med[cond == cond_lvls[1]][1],
    .groups = "drop"
  ) %>%
  dplyr::mutate(
    lbl = ifelse(d_med < 0,
                 paste0("\u0394=", "\u2212", sprintf("%.2f", abs(d_med))),
                 paste0("\u0394=+", sprintf("%.2f", d_med)))
  )

yr <- range(c(df$value, sum_df$mn - sum_df$sd, sum_df$mn + sum_df$sd), na.rm = TRUE)
yspan <- max(1e-4, diff(yr))
y_lbl <- yr[2] + yspan * 0.08
y_hi  <- yr[2] + yspan * 0.17
y_lo  <- yr[1] - yspan * 0.04
fmt_minus <- function(x) gsub("-", "\u2212", format(round(x, 2), trim = TRUE, scientific = FALSE))

pal_cond <- setNames(c("#2E6095", "#99CE78"), cond_lvls)
leg_lbls <- gsub("-", "\u2212", cond_lvls, fixed = TRUE)

nf <- length(feat_lvls)
max_ch <- max(nchar(feat_lvls))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(3.6, min(9.5, 1.6 + nf * 0.85))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.6, min(6.8, 2.7 + max_ch * 0.055))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
x_fs <- max(6.4, min(8.4, 8.0 - max(0, max_ch - 14) * 0.08))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL
y_lab <- if (!is.null(style$ylab) && nzchar(as.character(style$ylab))) as.character(style$ylab) else "UCell score"

p <- ggplot2::ggplot() +
  gghalves::geom_half_violin(
    data = left_df,
    ggplot2::aes(x = x_num, y = val_kde, group = feature, fill = cond),
    side = "l", trim = TRUE, scale = "width", width = 0.78, colour = NA, alpha = 0.94
  ) +
  gghalves::geom_half_violin(
    data = right_df,
    ggplot2::aes(x = x_num, y = val_kde, group = feature, fill = cond),
    side = "r", trim = TRUE, scale = "width", width = 0.78, colour = NA, alpha = 0.94
  ) +
  ggplot2::geom_linerange(
    data = sum_df,
    ggplot2::aes(x = x_pos, ymin = pmax(yr[1], mn - sd), ymax = mn + sd),
    colour = "#111111", linewidth = 0.65
  ) +
  ggplot2::geom_point(
    data = sum_df,
    ggplot2::aes(x = x_pos, y = mn),
    colour = "#111111", size = 1.85, shape = 16
  ) +
  ggplot2::geom_text(
    data = delta_df,
    ggplot2::aes(x = x_num, y = y_lbl, label = lbl),
    size = 2.35, colour = "#111111"
  ) +
  ggplot2::scale_fill_manual(values = pal_cond, labels = leg_lbls, name = NULL) +
  ggplot2::scale_x_continuous(breaks = seq_len(nf), labels = feat_lvls, limits = c(0.45, nf + 0.55)) +
  ggplot2::scale_y_continuous(limits = c(y_lo, y_hi), breaks = scales::pretty_breaks(n = 5), labels = fmt_minus, expand = c(0.01, 0)) +
  ggplot2::guides(fill = ggplot2::guide_legend(override.aes = list(colour = NA))) +
  ggplot2::labs(title = title_txt, x = NULL, y = y_lab) +
  ggplot2::theme_classic(base_size = 8.2, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.75),
    axis.line         = ggplot2::element_blank(),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
    plot.title        = ggplot2::element_text(size = 9.0, face = "bold", colour = "#111111", hjust = 0.5),
    axis.text.x       = ggplot2::element_text(angle = 38, hjust = 1, size = x_fs, colour = "#111111"),
    axis.text.y       = ggplot2::element_text(size = 7.6, colour = "#111111"),
    axis.title.y      = ggplot2::element_text(size = 8.4, face = "bold", colour = "#111111"),
    legend.position   = "top",
    legend.key.size   = grid::unit(9.5, "pt"),
    legend.text       = ggplot2::element_text(size = 7.6, colour = "#111111"),
    legend.margin     = ggplot2::margin(0, 0, 2, 0),
    plot.margin       = ggplot2::margin(6, 8, 6, 6)
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
