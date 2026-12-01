#!/usr/bin/env Rscript
# Template: visium-multichannel-coexpr-slimbar-grid (Iron Law 8A + 8B 4D Gold)
# Interface: spatial-spot-feature-table.csv (slice_id, spot_id, x, y, feature, value)
# Explicitly distinguishes blend_mode="rgb_mix" (Fig 6H true dual-color blend) vs "dominant_channel" (SFig 6B/C per-spot dominant channel)
# Cross-slice global q98 absolute scale + 0.0% uniform square frames + ultra-slim vertical stacked colorbars!

suppressPackageStartupMessages({
  library(ggplot2)
  library(cowplot)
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

csv_path <- file.path(data_dir, "spatial-spot-feature-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("slice_id", "spot_id", "x", "y", "feature", "value") %in% colnames(df)))
df$slice_id <- as.character(df$slice_id); df$feature <- as.character(df$feature)
df$x <- as.numeric(df$x); df$y <- as.numeric(df$y); df$value <- pmax(0, suppressWarnings(as.numeric(df$value)))
df$value[is.na(df$value)] <- 0

slices <- unique(df$slice_id)
feats  <- unique(df$feature)
nf <- min(4L, length(feats)); feats <- feats[seq_len(nf)]
df <- df[df$feature %in% feats, , drop = FALSE]

blend_mode <- if (!is.null(style$blend_mode)) tolower(as.character(style$blend_mode)) else "dominant_channel"
stopifnot(blend_mode %in% c("rgb_mix", "dominant_channel"))

# Cross-slice GLOBAL q98 absolute scale (never per-slice normalized!)
q98_global <- setNames(vapply(feats, function(ft) {
  vals <- df$value[df$feature == ft]
  q <- as.numeric(quantile(vals, 0.98, na.rm = TRUE))
  if (q <= 0) max(vals, 1.0) else q
}, numeric(1)), feats)

ch_pal <- c("#3B6FB6", "#D73027", "#2CA25F", "#756BB1")[seq_len(nf)]
names(ch_pal) <- feats
hex_rgb <- function(h) as.numeric(grDevices::col2rgb(h)) / 255
base_rgb <- hex_rgb("#E5E7EB")
ch_rgbs  <- lapply(ch_pal, hex_rgb)

square_pad_coord <- function(xv, yv, pad_mult = 1.07) {
  xr <- range(xv, na.rm = TRUE); yr <- range(yv, na.rm = TRUE)
  span <- max(diff(xr), diff(yr), 1e-6) * pad_mult
  cx <- mean(xr); cy <- mean(yr)
  ggplot2::coord_fixed(ratio = 1, xlim = c(cx - span / 2, cx + span / 2), ylim = c(cy - span / 2, cy + span / 2), expand = FALSE)
}

tiles <- lapply(slices, function(sid) {
  sub <- df[df$slice_id == sid, , drop = FALSE]
  wide <- sub %>% dplyr::select(spot_id, x, y, feature, value) %>%
    tidyr::pivot_wider(names_from = feature, values_from = value, values_fn = mean, values_fill = 0)
  for (ft in feats) if (!(ft %in% colnames(wide))) wide[[ft]] <- 0
  mat <- sapply(feats, function(ft) pmin(wide[[ft]] / q98_global[ft], 1.0))
  if (!is.matrix(mat)) mat <- matrix(mat, nrow = nrow(wide))

  if (blend_mode == "rgb_mix") {
    pt_col <- vapply(seq_len(nrow(mat)), function(i) {
      ws <- mat[i, ]
      tot <- min(1, sum(ws))
      if (tot < 1e-4) return("#E5E7EB")
      mix <- rep(0, 3)
      for (k in seq_len(nf)) mix <- mix + (ws[k] / sum(ws)) * ch_rgbs[[k]]
      m <- base_rgb * (1 - tot) + mix * tot
      grDevices::rgb(pmin(pmax(m[1], 0), 1), pmin(pmax(m[2], 0), 1), pmin(pmax(m[3], 0), 1))
    }, character(1))
    ord_v <- rowSums(mat)
  } else {
    dom_i <- max.col(mat, ties.method = "first")
    dom_v <- mat[cbind(seq_len(nrow(mat)), dom_i)]
    pt_col <- vapply(seq_len(nrow(mat)), function(i) {
      a <- dom_v[i]
      m <- base_rgb * (1 - a) + ch_rgbs[[dom_i[i]]] * a
      grDevices::rgb(m[1], m[2], m[3])
    }, character(1))
    ord_v <- dom_v
  }
  wide$pt_col <- pt_col; wide$ord_v <- ord_v
  wide <- wide[order(wide$ord_v), , drop = FALSE]
  ggplot2::ggplot(wide, ggplot2::aes(x, y)) +
    ggplot2::geom_point(colour = wide$pt_col, size = max(0.35, min(0.75, 2.2 / max(2, sqrt(length(slices))))), shape = 16, stroke = 0) +
    square_pad_coord(wide$x, wide$y, pad_mult = 1.07) +
    ggplot2::theme_void() +
    ggplot2::theme(panel.border = ggplot2::element_rect(colour = "#111111", fill = NA, linewidth = 0.6),
                   plot.margin = ggplot2::margin(2.5, 2.5, 2.5, 2.5))
})

ns <- length(slices)
ncol_v <- if (!is.null(style$ncol)) as.integer(style$ncol) else if (ns == 1L) 1L else if (ns <= 4L) 2L else 4L
nrow_v <- ceiling(ns / ncol_v)
p_grid <- cowplot::plot_grid(plotlist = tiles, ncol = ncol_v, nrow = nrow_v)

# Adaptive tick formatting: smallest number of decimals (0..6) that makes ALL tick labels distinct; else scientific notation.
fmt_ticks <- function(v) {
  for (d in 0:6) {
    lb <- formatC(v, format = "f", digits = d)
    if (!anyDuplicated(lb)) return(lb)
  }
  lb <- formatC(v, format = "e", digits = 2)
  if (!anyDuplicated(lb)) return(lb)
  formatC(v, format = "e", digits = 6)
}

# Iron Law 8B 4D: ultra-slim stacked vertical colorbars (~7.5 pt wide, H/W >= 4:1, total height <= 0.90x body!)
make_slim_bar <- function(ft, col_hi, qmax) {
  bdf <- data.frame(x = 1.0, y = seq(0, qmax, length.out = 60))
  tk_vals <- c(0, qmax / 2, qmax)
  tk_lbl <- fmt_ticks(tk_vals)
  stopifnot("colorbar tick labels must be distinguishable" = !anyDuplicated(tk_lbl))
  tdf <- data.frame(y = tk_vals, lbl = tk_lbl)
  short_ft <- if (nchar(ft) > 14) paste0(substr(ft, 1, 12), "...") else ft
  ggplot2::ggplot(bdf, ggplot2::aes(x = x, y = y, fill = y)) +
    ggplot2::geom_tile(width = 0.60) +
    ggplot2::scale_fill_gradient(low = "#E5E7EB", high = col_hi, limits = c(0, qmax)) +
    ggplot2::annotate("rect", xmin = 0.70, xmax = 1.30, ymin = 0, ymax = qmax, fill = NA, colour = "#333333", linewidth = 0.35) +
    ggplot2::geom_text(data = tdf, ggplot2::aes(x = 1.50, y = y, label = lbl), inherit.aes = FALSE, hjust = 0, size = 2.0, colour = "#111111") +
    ggplot2::annotate("text", x = 0.68, y = qmax * 1.12, label = short_ft, hjust = 0, vjust = 0, size = 2.2, fontface = "bold", colour = "#111111") +
    ggplot2::coord_cartesian(xlim = c(0.50, 4.40), ylim = c(-0.08 * qmax, qmax * 1.32), clip = "off") +
    ggplot2::theme_void() + ggplot2::theme(legend.position = "none", plot.margin = ggplot2::margin(2, 2, 2, 0))
}
bars <- lapply(seq_len(nf), function(i) make_slim_bar(feats[i], ch_pal[i], q98_global[feats[i]]))
p_bars <- cowplot::plot_grid(NULL, cowplot::plot_grid(plotlist = bars, ncol = 1), NULL, ncol = 1, rel_heights = c(0.06, 0.88, 0.06))
p_all <- cowplot::plot_grid(p_grid, p_bars, ncol = 2, rel_widths = c(0.86, 0.14))

tile_in <- if (ns == 1L) 2.6 else max(1.35, min(1.85, 6.4 / ncol_v))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(3.6, tile_in * ncol_v / 0.86)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.0, tile_in * nrow_v)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_all, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_all, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_all, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
