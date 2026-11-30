#!/usr/bin/env Rscript
# Template: visium-multislice-uniform-square-grid (Iron Law 8A/8B Gold)
# Interface: spatial-spot-feature-table.csv (slice_id, spot_id, x, y, feature, value, [group])
# Enforces 0.0% frame distortion via symmetric square_pad_coord + coord_fixed(1) and 1:1 compact horizontal colorbar!

suppressPackageStartupMessages({
  library(ggplot2)
  library(cowplot)
  library(dplyr)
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

csv_path <- file.path(data_dir, "spatial-spot-feature-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("slice_id", "spot_id", "x", "y", "feature", "value") %in% colnames(df)))
df$slice_id <- as.character(df$slice_id)
df$feature  <- as.character(df$feature)
df$x <- as.numeric(df$x); df$y <- as.numeric(df$y); df$value <- suppressWarnings(as.numeric(df$value))

slices <- unique(df$slice_id)
feats  <- unique(df$feature)
ns <- length(slices); nf <- length(feats)

framed <- if (!is.null(style$framed)) isTRUE(style$framed) else TRUE
pal_spec <- c("#3B4CC0", "#3D7399", "#5AB27C", "#E8E276", "#EE8242", "#D7191C")

square_pad_coord <- function(xv, yv, pad_mult = 1.07) {
  xr <- range(xv, na.rm = TRUE); yr <- range(yv, na.rm = TRUE)
  span <- max(diff(xr), diff(yr), 1e-6) * pad_mult
  cx <- mean(xr); cy <- mean(yr)
  ggplot2::coord_fixed(ratio = 1, xlim = c(cx - span / 2, cx + span / 2), ylim = c(cy - span / 2, cy + span / 2), expand = FALSE)
}

# Dedicated top column header row guarantees 0.00% frame height spread across all slice rows (Iron Law 8A!)
hdr_fs <- max(5.8, min(7.8, 8.2 - max(0, nf - 5) * 0.25))
hdr_tiles <- lapply(feats, function(ft) {
  lbl <- if (nchar(ft) > 22) paste0(substr(ft, 1, 20), "...") else ft
  ggplot2::ggplot() +
    ggplot2::annotate("text", x = 0.5, y = 0.35, label = lbl, size = hdr_fs / 2.845, colour = "#111111") +
    ggplot2::coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(0, 2.5, 0, 2.5))
})
p_hdr <- cowplot::plot_grid(NULL, cowplot::plot_grid(plotlist = hdr_tiles, ncol = nf), ncol = 2, rel_widths = c(0.08, 0.92))

row_plots <- lapply(slices, function(sid) {
  sub_s <- df[df$slice_id == sid, , drop = FALSE]
  sq <- square_pad_coord(sub_s$x, sub_s$y, pad_mult = 1.07)
  tiles <- lapply(feats, function(ft) {
    d <- sub_s[sub_s$feature == ft, , drop = FALSE]
    if (nrow(d) == 0L || all(is.na(d$value))) {
      p_na <- ggplot2::ggplot() +
        ggplot2::annotate("text", x = 0.5, y = 0.5, label = "NA", size = 3.0, colour = "#777777") +
        ggplot2::coord_fixed(ratio = 1, xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
        ggplot2::theme_void()
      if (framed) p_na <- p_na + ggplot2::theme(panel.border = ggplot2::element_rect(colour = "#111111", fill = "#F5F5F5", linewidth = 0.6))
      return(p_na + ggplot2::theme(plot.margin = ggplot2::margin(2.5, 2.5, 2.5, 2.5)))
    }
    vals <- d$value; vals[is.na(vals)] <- 0
    q99 <- as.numeric(quantile(vals, 0.99, na.rm = TRUE))
    mx <- if (q99 > 0) q99 else max(vals, 1e-6)
    d$sc <- pmin(pmax(vals / mx, 0), 1)
    d <- d[order(d$sc), , drop = FALSE]
    p_t <- ggplot2::ggplot(d, ggplot2::aes(x, y, colour = sc)) +
      ggplot2::geom_point(size = max(0.35, min(0.85, 2.4 / max(ns, nf))), shape = 16, stroke = 0) +
      ggplot2::scale_colour_gradientn(colours = pal_spec, limits = c(0, 1)) +
      sq + ggplot2::theme_void() +
      ggplot2::theme(legend.position = "none", plot.margin = ggplot2::margin(2.5, 2.5, 2.5, 2.5))
    if (framed) p_t <- p_t + ggplot2::theme(panel.border = ggplot2::element_rect(colour = "#111111", fill = NA, linewidth = 0.6))
    p_t
  })
  lbl <- cowplot::ggdraw() + cowplot::draw_label(if (nchar(sid) > 16) paste0(substr(sid, 1, 14), "...") else sid, angle = 90, size = 7.4, colour = "#111111")
  cowplot::plot_grid(lbl, cowplot::plot_grid(plotlist = tiles, ncol = nf), ncol = 2, rel_widths = c(0.08, 0.92))
})

# Iron Law 8B: compact bottom-right horizontal colorbar (~0.18x grid width)
leg_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
bar_lbl <- if (!is.null(style$legend_title)) as.character(style$legend_title) else "Cell density"
p_leg <- ggplot2::ggplot(leg_df, ggplot2::aes(x, y, fill = x)) +
  ggplot2::geom_tile() +
  ggplot2::scale_fill_gradientn(colours = pal_spec) +
  ggplot2::annotate("text", x = -0.08, y = 1, label = bar_lbl, hjust = 1, size = 2.7, colour = "#111111") +
  ggplot2::annotate("text", x = 0, y = 0.15, label = "Min", hjust = 0, size = 2.4, colour = "#111111") +
  ggplot2::annotate("text", x = 1, y = 0.15, label = "Max", hjust = 1, size = 2.4, colour = "#111111") +
  ggplot2::coord_cartesian(xlim = c(-1.25, 1.06), ylim = c(-0.22, 1.55), expand = FALSE, clip = "off") +
  ggplot2::theme_void() + ggplot2::theme(legend.position = "none", plot.margin = ggplot2::margin(0, 4, 0, 0))
leg_row <- cowplot::plot_grid(NULL, p_leg, ncol = 2, rel_widths = c(0.60, 0.40))

grid_body <- cowplot::plot_grid(plotlist = row_plots, ncol = 1, rel_heights = rep(1, ns))
p_all <- cowplot::plot_grid(p_hdr, grid_body, leg_row, ncol = 1, rel_heights = c(0.06, 0.85, 0.09))

tile_in <- max(1.1, min(1.85, 7.2 / max(nf, 3)))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.8, min(11.5, tile_in * nf / 0.90))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.6, min(9.5, tile_in * ns / 0.85))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_all, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_all, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_all, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
