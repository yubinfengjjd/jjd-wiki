#!/usr/bin/env Rscript
# Template: density-gradient-ridgeline (Iron Law 7/8 Gold)
# Interface: render-grouped-values.csv (precomputed observations grouped by a character label)

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggridges)
  library(RColorBrewer)
  library(scales)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
if (length(script_arg) == 0L) stop("Cannot resolve template root: run with Rscript code/render.R")
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
data_dir <- get_arg("--data")
out_dir <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
user_style_keys <- character(0)
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) { style[[k]] <- ov[[k]]; user_style_keys <- c(user_style_keys, k) }
}

style_scalar <- function(name, default) {
  v <- style[[name]]
  if (is.null(v) || length(v) == 0L) return(default)
  v <- unlist(v, recursive = FALSE, use.names = FALSE)
  if (length(v) == 0L || is.null(v[1])) default else v[1]
}
style_vector <- function(name, default) {
  v <- style[[name]]
  if (is.null(v) || length(v) == 0L) return(default)
  as.character(unlist(v, recursive = FALSE, use.names = FALSE))
}
num_style <- function(name, default, lo = NULL, hi = NULL) {
  v <- suppressWarnings(as.numeric(style_scalar(name, default))[1])
  if (!is.finite(v)) stop("style$", name, " must be a finite number")
  if (!is.null(lo) && v < lo) stop("style$", name, " must be at least ", lo)
  if (!is.null(hi) && v > hi) stop("style$", name, " must be at most ", hi)
  v
}
bool_style <- function(name, default = FALSE) {
  v <- style_scalar(name, default)
  if (is.logical(v)) return(isTRUE(v[1]))
  if (is.character(v)) return(tolower(v[1]) %in% c("true", "t", "1", "yes"))
  if (is.numeric(v)) return(v[1] != 0)
  default
}

read_input_csv <- function(path) {
  if (!file.exists(path)) stop("Missing input table: ", basename(path))
  header_line <- readLines(path, n = 1L, warn = FALSE, encoding = "UTF-8")
  if (length(header_line) == 0L || !nzchar(header_line)) stop("Input CSV has no header: ", basename(path))
  header_probe <- utils::read.csv(text = header_line, check.names = FALSE, stringsAsFactors = FALSE,
                                  colClasses = "character", na.strings = character())
  raw_names <- trimws(names(header_probe))
  if (any(!nzchar(raw_names))) stop("Input CSV contains empty column names")
  if (anyDuplicated(raw_names) > 0L) {
    dup <- unique(raw_names[duplicated(raw_names)])
    stop("Duplicate column names detected in input CSV: ", paste(dup, collapse = ", "))
  }
  utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE,
                  colClasses = "character", na.strings = "")
}

render_with_device <- function(open_device, path, draw_fn) {
  open_device(path)
  tryCatch(draw_fn(), finally = grDevices::dev.off())
  invisible(TRUE)
}

parse_numeric_strict <- function(raw, col) {
  raw <- as.character(raw)
  if (any(is.na(raw) | !nzchar(trimws(raw)))) stop(col, " must be non-blank finite numeric values")
  vals <- suppressWarnings(as.numeric(trimws(raw)))
  if (any(is.na(vals) | !is.finite(vals))) {
    stop(col, " must contain only finite numeric values; non-numeric, NaN or infinite cells are not allowed")
  }
  vals
}
unicode_minus <- function(x) gsub("-", "\u2212", x, fixed = TRUE)
measure_label_width_in <- function(text, pt = 10) {
  codes <- utf8ToInt(text)
  chars <- vapply(codes, function(cp) intToUtf8(cp), character(1), USE.NAMES = FALSE)
  if (!length(chars)) return(0)
  weights <- rep(0.65, length(chars))
  weights[chars %in% c(" ", "\t")] <- 0.25
  weights[chars %in% c(".", ",", ";", ":", "'", "`", "-", "_", "(", ")", "[", "]", "/", "\\", "+", "=", "<", ">")] <- 0.38
  weights[grepl("^[0-9]$", chars)] <- 0.62
  weights[grepl("^[a-z]$", chars)] <- 0.50
  weights[chars %in% c("f", "i", "j", "l", "r", "t", "I", "1")] <- 0.36
  weights[chars %in% c("m", "w")] <- 0.85
  weights[grepl("^[A-Z]$", chars)] <- 0.75
  weights[chars %in% c("M", "W")] <- 0.95
  weights[codes >= 0x2E80] <- 1.00
  sum(weights) * pt / 72
}

format_breaks_precise <- function(brks) {
  brks <- sort(unique(as.numeric(brks)))
  tol <- 1e-8 * max(1, max(abs(brks)))
  for (d in 0:10) {
    labs <- formatC(brks, format = "f", digits = d)
    parsed <- suppressWarnings(as.numeric(labs))
    if (all(is.finite(parsed)) && max(abs(parsed - brks)) <= tol && length(unique(labs)) == length(brks)) {
      labs[abs(brks) <= tol] <- formatC(0, format = "f", digits = d)
      return(unicode_minus(labs))
    }
  }
  labs <- formatC(brks, format = "g", digits = 9)
  parsed <- suppressWarnings(as.numeric(labs))
  if (!all(is.finite(parsed)) || max(abs(parsed - brks)) > tol * 10 || length(unique(labs)) != length(brks)) {
    stop("Cannot format accurate distinct X-axis breaks for this numeric range")
  }
  unicode_minus(labs)
}
choose_x_breaks <- function(x_range, panel_w_in) {
  max_n <- max(3L, min(6L, floor(panel_w_in / 0.85)))
  x_range <- sort(as.numeric(x_range))
  if (diff(x_range) <= 0) stop("value must span a non-zero numeric range")
  inner_breaks <- function(z) {
    z <- sort(unique(z[is.finite(z)]))
    z[z >= x_range[1] - 1e-12 * max(1, abs(x_range[1])) & z <= x_range[2] + 1e-12 * max(1, abs(x_range[2]))]
  }
  est_width <- function(labs) {
    sum(vapply(labs, measure_label_width_in, numeric(1), pt = 10)) + length(labs) * 0.28
  }
  for (n in seq(max_n, 2L, by = -1L)) {
    brks <- inner_breaks(pretty(x_range, n = n))
    if (length(brks) < 2L) next
    labs <- format_breaks_precise(brks)
    estimate_in <- est_width(labs)
    if (estimate_in <= panel_w_in) {
      return(list(breaks = brks, labels = labs, estimate_in = estimate_in, n = length(brks)))
    }
  }
  for (n_fallback in c(3L, 2L)) {
    brks <- seq(x_range[1], x_range[2], length.out = n_fallback)
    labs <- format_breaks_precise(brks)
    estimate_in <- est_width(labs)
    if (estimate_in <= panel_w_in || n_fallback == 2L) {
      return(list(breaks = brks, labels = labs,
                  estimate_in = estimate_in, n = length(brks)))
    }
  }
}

csv_path <- file.path(data_dir, "render-grouped-values.csv")
table <- read_input_csv(csv_path)
if (nrow(table) == 0L) stop("render-grouped-values.csv must contain at least one observation")
group_col <- as.character(style_scalar("group_col", "group"))
if (!group_col %in% c("group", "celltype")) stop("style$group_col must be group or celltype")
missing_cols <- setdiff(c(group_col, "value"), colnames(table))
if (length(missing_cols) > 0L) stop("Missing required columns: ", paste(missing_cols, collapse = ", "))

table$category <- trimws(as.character(table[[group_col]]))
if (any(is.na(table$category) | !nzchar(table$category))) stop(group_col, " labels must be non-empty character values")
table$value <- parse_numeric_strict(table$value, "value")
samples <- split(table$value, table$category)
if (length(samples) < 2L) stop("Supply at least two non-empty groups")
if (any(lengths(samples) < 3L) || any(vapply(samples, function(x) length(unique(x)) < 2L, logical(1)))) {
  stop("Each group must contain at least three observations and two distinct values")
}

order_by <- as.character(style_scalar("order_by", "input"))
levels <- switch(order_by,
  input = unique(table$category),
  median = names(sort(vapply(samples, stats::median, numeric(1)), na.last = FALSE)),
  alpha = sort(unique(table$category)),
  stop("Unknown style$order_by: use input, median, or alpha")
)
if (length(levels) != length(samples) || any(!levels %in% names(samples))) stop("Could not resolve group order")
table$category <- factor(table$category, levels = levels)
n_groups <- length(levels)

ridge_scale <- num_style("ridge_scale", 1.0, lo = 0.1)
ridge_linewidth <- num_style("ridge_linewidth", 0.85, lo = 0.1)
show_median <- bool_style("show_median", FALSE)
value_label <- as.character(style_scalar("value_label", "Value"))
legend_title <- as.character(style_scalar("legend_title", "density"))
y_label <- style_scalar("y_label", NULL)
if (is.null(y_label) || !nzchar(trimws(as.character(y_label)))) y_label <- group_col
y_label <- as.character(y_label)
dpi <- num_style("dpi", 300, lo = 50)
base_width <- num_style("width_in", 6.6, lo = 0.5)
base_height <- num_style("height_in", 5.2, lo = 0.5)
palette <- style_vector("palette", grDevices::colorRampPalette(rev(RColorBrewer::brewer.pal(11, "Spectral")))(32))
if (length(palette) < 2L) stop("style$palette must contain at least two colors")
bad_color <- vapply(palette, function(z) inherits(try(grDevices::col2rgb(z), silent = TRUE), "try-error"), logical(1))
if (any(bad_color)) stop("style$palette contains invalid colors: ", paste(palette[bad_color], collapse = ", "))

max_y_chars <- max(nchar(levels, type = "chars"))
max_y_width_in <- max(vapply(levels, measure_label_width_in, numeric(1), pt = 10))
y_lab_in <- max(0.65, max_y_chars * 0.085 + 0.35, max_y_width_in + 0.35)
legend_in <- 1.15
min_panel_w <- 3.2
req_w <- y_lab_in + min_panel_w + legend_in
req_h <- max(5.2, 1.15 + n_groups * 0.56)
width_explicit <- "width_in" %in% user_style_keys
height_explicit <- "height_in" %in% user_style_keys
width_in <- if (width_explicit) base_width else max(base_width, req_w)
height_in <- if (height_explicit) base_height else max(base_height, req_h)
explicit_min_w <- y_lab_in + 2.0 + legend_in
if (width_explicit && width_in < explicit_min_w - 1e-6) {
  stop(sprintf("Explicit width_in %.3f is too small; minimum width_in %.3f is required for the Y labels and density legend", width_in, explicit_min_w))
}
if (height_explicit && height_in < req_h - 1e-6) {
  stop(sprintf("Explicit height_in %.3f is too small; minimum height_in %.3f is required for %d ridge groups", height_in, req_h, n_groups))
}

x_range <- range(table$value, finite = TRUE)
choose_for_width <- function(w) {
  panel_w_in <- w - y_lab_in - legend_in
  if (panel_w_in <= 0.4) stop("Internal layout error: no positive X panel width")
  z <- choose_x_breaks(x_range, panel_w_in)
  z$panel_w_in <- panel_w_in
  z
}
x_break_layout <- choose_for_width(width_in)
if (!width_explicit) {
  for (iter in seq_len(12L)) {
    if (x_break_layout$estimate_in <= x_break_layout$panel_w_in) break
    width_in <- width_in * (x_break_layout$estimate_in / x_break_layout$panel_w_in) * 1.08 + 0.05
    x_break_layout <- choose_for_width(width_in)
  }
} else if (x_break_layout$estimate_in > x_break_layout$panel_w_in + 1e-6) {
  need_w <- width_in + (x_break_layout$estimate_in - x_break_layout$panel_w_in) + 0.15
  stop(sprintf("Explicit width_in %.3f is too small; minimum width_in %.3f is required to avoid X-axis tick collision", width_in, need_w))
}

plot <- ggplot2::ggplot(table, ggplot2::aes(x = value, y = category, fill = ggplot2::after_stat(density))) +
  ggridges::geom_density_ridges_gradient(
    scale = ridge_scale,
    rel_min_height = 0,
    colour = "#000000",
    linewidth = ridge_linewidth,
    quantile_lines = show_median,
    quantiles = 2
  ) +
  ggplot2::scale_fill_gradientn(
    colours = palette,
    name = legend_title,
    guide = ggplot2::guide_colorbar(barwidth = grid::unit(4.2, "mm"), barheight = grid::unit(22, "mm"))
  ) +
  ggplot2::scale_x_continuous(breaks = x_break_layout$breaks, labels = x_break_layout$labels) +
  ggplot2::scale_y_discrete(expand = ggplot2::expansion(add = c(0.18, 1.15))) +
  ggplot2::labs(x = value_label, y = y_label) +
  ggplot2::theme_grey(base_size = 11) +
  ggplot2::theme(
    panel.background = ggplot2::element_rect(fill = "#EBEBEB", colour = NA),
    plot.background = ggplot2::element_rect(fill = "#FFFFFF", colour = NA),
    panel.border = ggplot2::element_rect(colour = "#000000", linewidth = 1.4, fill = NA),
    panel.grid = ggplot2::element_blank(),
    axis.line = ggplot2::element_blank(),
    axis.ticks = ggplot2::element_blank(),
    axis.text = ggplot2::element_text(colour = "#333333", size = 10),
    axis.title = ggplot2::element_text(colour = "#000000", size = 11.5),
    legend.title = ggplot2::element_text(colour = "#000000", size = 10),
    legend.text = ggplot2::element_text(colour = "#333333", size = 9),
    plot.margin = ggplot2::margin(8, 8, 8, 8, unit = "pt")
  )

dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
for (format in c("png", "pdf", "svg")) {
  path <- file.path(out_dir, paste0("figure.", format))
  device <- switch(format,
    png = function(p) grDevices::png(p, width = width_in, height = height_in, units = "in", res = dpi, bg = "white"),
    pdf = function(p) grDevices::cairo_pdf(p, width = width_in, height = height_in, bg = "white"),
    svg = function(p) grDevices::svg(p, width = width_in, height = height_in, bg = "white")
  )
  render_with_device(device, path, function() print(plot))
}
