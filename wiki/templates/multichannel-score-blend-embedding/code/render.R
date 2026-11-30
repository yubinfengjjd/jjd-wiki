#!/usr/bin/env Rscript
# Template: multichannel-score-blend-embedding (Iron Law 7/8 Gold)
# Interface: render-umap-feature-long.csv (cell_id, umap_1, umap_2, feature, value)
# Blends 2 to 4 channels on embedding with Iron Law 8B compact stacked mini vertical colorbars (<=0.85x cloud height)

suppressPackageStartupMessages({
  library(ggplot2)
  library(cowplot)
  library(tidydr)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(jsonlite)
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
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) style[[k]] <- ov[[k]]
}

csv_path <- file.path(data_dir, "render-umap-feature-long.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cell_id", "umap_1", "umap_2", "feature", "value") %in% colnames(df)))
df$umap_1 <- as.numeric(df$umap_1); df$umap_2 <- as.numeric(df$umap_2); df$value <- as.numeric(df$value)
feats <- unique(as.character(df$feature))
nf <- min(4L, length(feats))
feats <- feats[seq_len(nf)]
df <- df[df$feature %in% feats, , drop = FALSE]

ch_cols <- c("#D73027", "#3B6FB6", "#1B9E77", "#7570B3")[seq_len(nf)]
names(ch_cols) <- feats

# Per-channel q02-q98 normalization
scaled_list <- list()
ranges_list <- list()
for (ft in feats) {
  sub <- df[df$feature == ft, , drop = FALSE]
  q02 <- as.numeric(quantile(sub$value, 0.02, na.rm = TRUE))
  q98 <- as.numeric(quantile(sub$value, 0.98, na.rm = TRUE))
  if (q98 <= q02) q98 <- q02 + 1e-4
  sub$sc <- pmin(pmax((sub$value - q02) / (q98 - q02), 0), 1)
  scaled_list[[ft]] <- sub
  ranges_list[[ft]] <- c(q02, q98)
}
wide <- dplyr::bind_rows(scaled_list) %>%
  dplyr::select(cell_id, umap_1, umap_2, feature, sc) %>%
  tidyr::pivot_wider(names_from = feature, values_from = sc, values_fn = mean, values_fill = 0)

mat <- as.matrix(wide[, feats, drop = FALSE])
dom_idx <- max.col(mat, ties.method = "first")
dom_val <- mat[cbind(seq_len(nrow(mat)), dom_idx)]

hex_to_rgb01 <- function(h) as.numeric(grDevices::col2rgb(h)) / 255
base_rgb <- hex_to_rgb01("#ECEFF4")
ch_rgb <- lapply(ch_cols, hex_to_rgb01)
pt_col <- vapply(seq_len(nrow(mat)), function(i) {
  a <- dom_val[i]
  c_rgb <- ch_rgb[[dom_idx[i]]]
  m <- base_rgb * (1 - a) + c_rgb * a
  grDevices::rgb(m[1], m[2], m[3])
}, character(1))
wide$pt_col <- pt_col
wide$ord_v <- dom_val
wide <- wide[order(wide$ord_v), , drop = FALSE]

p_main <- ggplot2::ggplot(wide, ggplot2::aes(umap_1, umap_2)) +
  ggplot2::geom_point(colour = wide$pt_col, size = 0.85, alpha = 0.92, stroke = 0) +
  ggplot2::labs(x = if (!is.null(style$x_lab)) style$x_lab else "DC_1",
                y = if (!is.null(style$y_lab)) style$y_lab else "DC_2") +
  tidydr::theme_dr(xlength = 0.18, ylength = 0.18, arrow = grid::arrow(length = grid::unit(0.14, "cm"), type = "closed")) +
  ggplot2::theme(panel.grid = ggplot2::element_blank(), axis.title = ggplot2::element_text(size = 7.6, colour = "#111111"),
                 plot.margin = ggplot2::margin(8, 4, 6, 6))

# Iron Law 8B: compact stacked vertical slim colorbars (<= 0.80x point-cloud height!)
make_mini_bar <- function(ft, col_hi, rng_v) {
  bdf <- data.frame(x = 1, y = seq(0, 1, length.out = 60))
  tdf <- data.frame(y = c(0, 0.5, 1), lbl = sprintf("%.2f", c(rng_v[1], mean(rng_v), rng_v[2])))
  short_ft <- if (nchar(ft) > 18) paste0(substr(ft, 1, 16), "...") else ft
  ggplot2::ggplot(bdf, ggplot2::aes(x = x, y = y, fill = y)) +
    ggplot2::geom_tile(width = 0.55) +
    ggplot2::scale_fill_gradient(low = "#ECEFF4", high = col_hi) +
    ggplot2::annotate("rect", xmin = 0.725, xmax = 1.275, ymin = 0, ymax = 1, fill = NA, colour = "#333333", linewidth = 0.3) +
    ggplot2::geom_text(data = tdf, aes(x = 1.42, y = y, label = lbl), inherit.aes = FALSE, hjust = 0, size = 2.0, colour = "#111111") +
    ggplot2::annotate("text", x = 0.72, y = 1.15, label = short_ft, hjust = 0, vjust = 0, size = 2.15, fontface = "bold", colour = "#111111") +
    ggplot2::coord_cartesian(xlim = c(0.6, 3.8), ylim = c(-0.08, 1.38), clip = "off") +
    ggplot2::theme_void() + ggplot2::theme(legend.position = "none", plot.margin = ggplot2::margin(2, 2, 2, 0))
}
bars <- lapply(seq_len(nf), function(i) make_mini_bar(feats[i], ch_cols[i], ranges_list[[feats[i]]]))
bar_col <- cowplot::plot_grid(NULL, cowplot::plot_grid(plotlist = bars, ncol = 1), NULL, ncol = 1, rel_heights = c(0.12, 0.76, 0.12))
p_out <- cowplot::plot_grid(p_main, bar_col, ncol = 2, rel_widths = c(0.74, 0.26))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 5.2
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 3.8
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_out, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_out, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_out, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
