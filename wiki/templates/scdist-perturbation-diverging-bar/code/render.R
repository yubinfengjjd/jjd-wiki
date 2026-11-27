#!/usr/bin/env Rscript
# ==============================================================================
# Template: scdist-perturbation-diverging-bar (Iron Law 7 Gold)
# Interface: deg-result-table (gene, group_case, group_ctrl, log2FC, p_val, padj)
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

csv_path <- file.path(data_dir, "deg-result-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("gene", "group_case", "group_ctrl", "log2FC") %in% colnames(df)))
df$gene <- as.character(df$gene)
df$score <- as.numeric(df$log2FC)
df <- df[is.finite(df$score), , drop = FALSE]
stopifnot(nrow(df) >= 2L)

# Keep top N positive and negative if large DEG table passed
max_each <- if (!is.null(style$top_n_per_side)) as.integer(style$top_n_per_side) else 15L
if (nrow(df) > max_each * 2L) {
  pos_df <- df %>% dplyr::filter(score >= 0) %>% dplyr::arrange(dplyr::desc(score)) %>% dplyr::slice_head(n = max_each)
  neg_df <- df %>% dplyr::filter(score < 0)  %>% dplyr::arrange(score) %>% dplyr::slice_head(n = max_each)
  df <- dplyr::bind_rows(neg_df, pos_df)
}

df <- df %>%
  dplyr::arrange(score) %>%
  dplyr::mutate(
    gene = factor(make.unique(gene), levels = make.unique(gene)),
    dir  = factor(ifelse(score >= 0, "Positive", "Negative"), levels = c("Negative", "Positive"))
  )

grp_case <- gsub("-", "\u2212", as.character(df$group_case[1]), fixed = TRUE)
grp_ctrl <- gsub("-", "\u2212", as.character(df$group_ctrl[1]), fixed = TRUE)
n_g <- nrow(df)
lim_x <- max(abs(df$score), na.rm = TRUE) * 1.15
if (!is.finite(lim_x) || lim_x <= 0) lim_x <- 1.0
fmt_minus <- function(x) gsub("-", "\u2212", format(x, trim = TRUE, scientific = FALSE))

max_ch <- max(nchar(as.character(df$gene)))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(3.6, min(7.5, 2.4 + max_ch * 0.08))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.2, min(9.5, 1.4 + n_g * 0.22))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
y_fs <- max(6.0, min(8.2, 7.6 - max(0, max_ch - 14) * 0.09))
x_lab <- if (!is.null(style$xlab) && nzchar(as.character(style$xlab))) as.character(style$xlab) else "Condition difference"
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

y_neg_arr <- max(2.2, min(n_g - 1.5, n_g * 0.54))
y_pos_arr <- max(1.6, min(n_g - 2.0, n_g * 0.44))

p <- ggplot2::ggplot(df, ggplot2::aes(x = score, y = gene, fill = dir)) +
  ggplot2::geom_col(width = 0.74, colour = "#222222", linewidth = 0.25) +
  ggplot2::geom_vline(xintercept = 0, colour = "#111111", linewidth = 0.55) +
  ggplot2::scale_fill_manual(values = c("Negative" = "#296097", "Positive" = "#B2DB87"), name = NULL, drop = FALSE) +
  ggplot2::annotate(
    "segment", x = -lim_x * 0.06, xend = -lim_x * 0.88, y = y_neg_arr, yend = y_neg_arr,
    colour = "#111111", linewidth = 0.50,
    arrow = grid::arrow(length = grid::unit(1.6, "mm"), type = "closed")
  ) +
  ggplot2::annotate(
    "text", x = -lim_x * 0.90, y = min(n_g + 0.2, y_neg_arr + max(0.8, n_g * 0.07)),
    label = paste0("Higher in\n", grp_ctrl),
    hjust = 0, vjust = 0, size = 2.25, colour = "#296097", fontface = "bold", lineheight = 0.94
  ) +
  ggplot2::annotate(
    "segment", x = lim_x * 0.06, xend = lim_x * 0.88, y = y_pos_arr, yend = y_pos_arr,
    colour = "#111111", linewidth = 0.50,
    arrow = grid::arrow(length = grid::unit(1.6, "mm"), type = "closed")
  ) +
  ggplot2::annotate(
    "text", x = lim_x * 0.90, y = max(1.1, y_pos_arr - max(0.8, n_g * 0.07)),
    label = paste0("Higher in\n", grp_case),
    hjust = 1, vjust = 1, size = 2.25, colour = "#4B7E2D", fontface = "bold", lineheight = 0.94
  ) +
  ggplot2::scale_x_continuous(limits = c(-lim_x, lim_x), breaks = scales::pretty_breaks(n = 5), labels = fmt_minus) +
  ggplot2::labs(title = title_txt, x = x_lab, y = NULL) +
  ggplot2::theme_classic(base_size = 8.2, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.80),
    axis.line         = ggplot2::element_blank(),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
    axis.text.y       = ggplot2::element_text(size = y_fs, face = "italic", colour = "#111111"),
    axis.text.x       = ggplot2::element_text(size = 7.4, colour = "#111111"),
    axis.title.x      = ggplot2::element_text(size = 8.4, face = "bold", colour = "#111111"),
    plot.title        = ggplot2::element_text(size = 9.2, face = "bold", colour = "#111111", hjust = 0.5),
    legend.position   = c(0.80, 0.12),
    legend.background = ggplot2::element_rect(fill = "white", colour = "#111111", linewidth = 0.45),
    legend.key.size   = grid::unit(8.5, "pt"),
    legend.text       = ggplot2::element_text(size = 7.0, colour = "#111111"),
    legend.margin     = ggplot2::margin(2, 4, 2, 4),
    plot.margin       = ggplot2::margin(8, 8, 6, 6)
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
