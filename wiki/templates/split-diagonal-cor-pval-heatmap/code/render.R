#!/usr/bin/env Rscript
# Template: split-diagonal-cor-pval-heatmap (Iron Law 7/8 Gold)
# Interface: correlation-pvalue-matrix.csv (precomputed pair correlations and upstream probabilities)

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggnewscale)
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

parse_numeric_column <- function(raw, col, lo, hi, require_nonblank = TRUE) {
  raw <- as.character(raw)
  nonblank <- !is.na(raw) & nzchar(trimws(raw))
  if (require_nonblank && any(!nonblank)) stop(col, " must be non-blank finite numeric values in [", lo, ", ", hi, "]")
  out <- rep(NA_real_, length(raw))
  if (any(nonblank)) {
    vals <- suppressWarnings(as.numeric(trimws(raw[nonblank])))
    if (any(is.na(vals) | !is.finite(vals) | vals < lo | vals > hi)) {
      stop(col, " must contain only finite numeric values in [", lo, ", ", hi, "]")
    }
    out[nonblank] <- vals
  }
  list(value = out, nonblank = nonblank)
}
parse_integer_order <- function(raw, labels, col) {
  if (is.null(raw)) return(NULL)
  raw <- as.character(raw)
  if (any(is.na(raw) | !nzchar(trimws(raw)))) stop(col, " must be non-blank finite positive integers when present")
  vals <- suppressWarnings(as.numeric(trimws(raw)))
  if (any(is.na(vals) | !is.finite(vals) | vals < 1 | abs(vals - round(vals)) >= 1e-8)) {
    stop(col, " must contain only finite positive integer ordering values")
  }
  vals <- round(vals)
  key <- data.frame(label = labels, value = vals, stringsAsFactors = FALSE)
  by_label <- split(key$value, key$label)
  inconsistent <- names(by_label)[vapply(by_label, function(z) length(unique(z)) > 1L, logical(1))]
  if (length(inconsistent) > 0L) stop(col, " has conflicting ordering values for: ", paste(utils::head(inconsistent, 4), collapse = ", "))
  order_map <- vapply(by_label, function(z) z[1], numeric(1))
  if (anyDuplicated(unname(order_map)) > 0L) stop(col, " must be a one-to-one mapping to axis labels; duplicate ordering values are not allowed")
  order_map
}
ordered_axis <- function(labels, order_map) {
  u <- unique(labels)
  if (is.null(order_map)) return(u)
  if (any(!u %in% names(order_map))) stop("Ordering values do not cover every axis label")
  u[order(order_map[u], u)]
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
format_scale_breaks <- function(x) {
  out <- rep("", length(x))
  ok <- is.finite(x)
  if (!any(ok)) return(out)
  xf <- as.numeric(x[ok])
  scale_ref <- max(abs(xf), 1e-12)
  tol <- 1e-8 * scale_ref
  chosen <- NULL
  for (d in 0:8) {
    cand <- formatC(xf, format = "f", digits = d)
    parsed <- suppressWarnings(as.numeric(cand))
    if (all(is.finite(parsed)) && max(abs(parsed - xf)) <= tol && length(unique(cand)) == length(unique(xf))) {
      cand <- sub("(\\.[0-9]*?)0+$", "\\1", cand)
      cand <- sub("\\.$", "", cand)
      cand[abs(xf) <= tol] <- "0"
      if (length(unique(cand)) == length(unique(xf))) {
        chosen <- cand
        break
      }
    }
  }
  if (is.null(chosen)) {
    chosen <- ifelse(abs(xf) <= tol, "0", formatC(xf, format = "e", digits = 2))
  }
  out[ok] <- unicode_minus(chosen)
  out
}
format_cor <- function(r) unicode_minus(formatC(r, format = "f", digits = 2))
format_p <- function(p) unicode_minus(formatC(p, format = "e", digits = 2))
wrap_title <- function(s, width = 18) paste(strwrap(s, width = width), collapse = "\n")
clamp <- function(x, lo, hi) min(hi, max(lo, x))

csv_path <- file.path(data_dir, "correlation-pvalue-matrix.csv")
table <- read_input_csv(csv_path)
if (nrow(table) == 0L) stop("correlation-pvalue-matrix.csv must contain at least one pair row")
p_col <- as.character(style_scalar("p_col", "p_value"))
if (!p_col %in% c("p_value", "p_adj")) stop("style$p_col must be p_value or p_adj")
required <- c("row", "column", "correlation", "p_value")
missing_cols <- setdiff(required, colnames(table))
if (p_col == "p_adj") missing_cols <- union(missing_cols, "p_adj")
missing_cols <- setdiff(missing_cols, colnames(table))
if (length(missing_cols) > 0L) stop("Missing required columns: ", paste(missing_cols, collapse = ", "))

table$row <- trimws(as.character(table$row))
table$column <- trimws(as.character(table$column))
if (any(is.na(table$row) | !nzchar(table$row))) stop("row labels must be non-empty character values")
if (any(is.na(table$column) | !nzchar(table$column))) stop("column labels must be non-empty character values")
cor_parsed <- parse_numeric_column(table$correlation, "correlation", -1, 1, require_nonblank = TRUE)
table$correlation <- cor_parsed$value
pvalue_parsed <- parse_numeric_column(table$p_value, "p_value", 0, 1, require_nonblank = TRUE)
table$p_value <- pvalue_parsed$value
has_padj <- "p_adj" %in% colnames(table)
padj_nonblank <- rep(FALSE, nrow(table))
if (has_padj) {
  padj_parsed <- parse_numeric_column(table$p_adj, "p_adj", 0, 1, require_nonblank = identical(p_col, "p_adj"))
  table$p_adj <- padj_parsed$value
  padj_nonblank <- padj_parsed$nonblank
}
if (anyDuplicated(table[c("row", "column")]) > 0L) stop("Expected exactly one row for each row-column pair")
u_rows <- unique(table$row)
u_cols <- unique(table$column)
if (nrow(table) != length(u_rows) * length(u_cols)) {
  stop("Expected a complete Cartesian product of every row label and every column label")
}

row_order_map <- if ("row_order" %in% colnames(table)) parse_integer_order(table$row_order, table$row, "row_order") else NULL
col_order_map <- if ("column_order" %in% colnames(table)) parse_integer_order(table$column_order, table$column, "column_order") else NULL

is_square <- length(u_rows) >= 2L && setequal(u_rows, u_cols)
if (is_square) {
  vars <- union(u_rows, u_cols)
  row_seq <- if (!is.null(row_order_map)) names(sort(row_order_map[vars])) else vars
  col_seq <- if (!is.null(col_order_map)) names(sort(col_order_map[vars])) else vars
  if (!is.null(row_order_map) && !is.null(col_order_map) && !identical(row_seq, col_seq)) {
    stop("row_order and column_order define different variable orders in a symmetric square matrix")
  }
  shared_seq <- if (!is.null(row_order_map)) row_seq else if (!is.null(col_order_map)) col_seq else vars
  columns <- shared_seq
  rows <- rev(shared_seq)

  ri <- match(table$row, vars)
  ci <- match(table$column, vars)
  make_matrix <- function(values) {
    m <- matrix(NA_real_, nrow = length(vars), ncol = length(vars), dimnames = list(vars, vars))
    m[cbind(ri, ci)] <- values
    m
  }
  cor_mat <- make_matrix(table$correlation)
  pval_mat <- make_matrix(table$p_value)
  padj_mat <- if (has_padj) make_matrix(table$p_adj) else NULL
  conflicts <- character(0)
  for (ia in seq_len(length(vars) - 1L)) for (ib in (ia + 1L):length(vars)) {
    pair_name <- paste0(vars[ia], "/", vars[ib])
    if (!is.finite(cor_mat[ia, ib]) || !is.finite(cor_mat[ib, ia]) || abs(cor_mat[ia, ib] - cor_mat[ib, ia]) > 1e-6) {
      conflicts <- c(conflicts, paste0(pair_name, " correlation"))
    }
    if (!is.finite(pval_mat[ia, ib]) || !is.finite(pval_mat[ib, ia]) || abs(pval_mat[ia, ib] - pval_mat[ib, ia]) > 1e-6) {
      conflicts <- c(conflicts, paste0(pair_name, " p_value"))
    }
    if (!is.null(padj_mat)) {
      a <- padj_mat[ia, ib]
      b <- padj_mat[ib, ia]
      if ((!is.finite(a) && is.finite(b)) || (is.finite(a) && !is.finite(b)) ||
          (is.finite(a) && is.finite(b) && abs(a - b) > 1e-6)) {
        conflicts <- c(conflicts, paste0(pair_name, " p_adj"))
      }
    }
  }
  if (length(conflicts) > 0L) {
    stop("Symmetric square variable matrix has conflicting (a, b) vs (b, a) values for: ",
         paste(utils::head(conflicts, 6), collapse = ", "))
  }
} else {
  columns <- ordered_axis(table$column, col_order_map)
  rows <- rev(ordered_axis(table$row, row_order_map))
}

x_index <- match(table$column, columns)
y_index <- match(table$row, rows)
if (anyNA(x_index) || anyNA(y_index)) stop("Could not align row and column labels to the heatmap axes")
table$x <- x_index
table$y <- y_index

p_transform <- as.character(style_scalar("p_transform", "raw"))
if (!p_transform %in% c("raw", "neglog10")) stop("style$p_transform must be raw or neglog10")
p_max <- num_style("p_max", 0.5, lo = 1e-12, hi = 1)
p_cap <- num_style("p_cap", 6, lo = 1e-9)
cor_label <- as.character(style_scalar("cor_label", "Correlation"))
p_selected <- table[[p_col]]
if (any(!is.finite(p_selected) | p_selected < 0 | p_selected > 1)) stop(p_col, " must contain finite values in [0, 1]")
if (identical(p_transform, "neglog10")) {
  table$p_fill <- pmin(-log10(p_selected), p_cap)
  p_limits <- c(0, p_cap)
  raw_p_title <- if (p_col == "p_adj") "Adjusted P" else "Raw P"
  p_title <- paste0("\u2212log10(", raw_p_title, ")")
  p_breaks <- seq(0, p_cap, length.out = 6)
} else {
  table$p_fill <- p_selected
  p_limits <- c(0, p_max)
  p_title <- if (p_col == "p_adj") "Adjusted P" else "P-value"
  p_breaks <- seq(0, p_max, length.out = 6)
}
table$p_fill_norm <- if (p_limits[2] > 0) pmin(pmax(table$p_fill / p_limits[2], 0), 1) else rep(0, nrow(table))

show_values <- bool_style("show_values", TRUE)
title <- style_scalar("title", "")
title <- if (is.null(title)) "" else as.character(title)
x_lab <- style_scalar("x_lab", "Column")
x_lab <- if (is.null(x_lab)) "Column" else as.character(x_lab)
y_lab <- style_scalar("y_lab", "Row")
y_lab <- if (is.null(y_lab)) "Row" else as.character(y_lab)
dpi <- num_style("dpi", 300, lo = 50)
base_width <- num_style("width_in", 6.6, lo = 0.5)
base_height <- num_style("height_in", 4.4, lo = 0.5)
line_width <- num_style("line_width", 0.55, lo = 0.1)
cell_aspect <- num_style("cell_aspect", 2.22, lo = 0.5, hi = 4.0)

cor_breaks <- seq(-1, 1, by = 0.5)
cor_break_labels <- format_scale_breaks(cor_breaks)
p_break_labels <- format_scale_breaks(p_breaks)
cor_title_wrapped <- wrap_title(cor_label, 18)
p_title_wrapped <- wrap_title(p_title, 18)
legend_lines <- c(strsplit(cor_title_wrapped, "\n", fixed = TRUE)[[1]], strsplit(p_title_wrapped, "\n", fixed = TRUE)[[1]])
max_leg_chars <- max(nchar(legend_lines, type = "chars"))
max_y_chars <- max(nchar(rows, type = "chars"))
max_x_chars <- max(nchar(columns, type = "chars"))
nr <- length(rows)
nc <- length(columns)
cell_text_size <- if ("cell_text_size" %in% names(style)) {
  num_style("cell_text_size", 3.1, lo = 1)
} else {
  clamp(3.1 - 0.10 * max(0, max(nr, nc) - 5), 2.1, 3.1)
}

cell_h_in <- clamp(4.25 / max(nr, 3), 0.62, 0.88)
cell_w_in <- cell_h_in * cell_aspect
max_y_width_in <- max(vapply(rows, measure_label_width_in, numeric(1), pt = 10))
max_x_width_in <- max(vapply(columns, measure_label_width_in, numeric(1), pt = 10))
max_leg_width_in <- max(
  vapply(legend_lines, measure_label_width_in, numeric(1), pt = 9.5),
  vapply(c(cor_break_labels, p_break_labels), measure_label_width_in, numeric(1), pt = 8.5) + 0.35
)
y_axis_in <- max(0.75, max_y_chars * 0.085 + 0.55, max_y_width_in + 0.55)
x_axis_in <- max(0.85, max_x_chars * 0.062 + 0.65, max_x_width_in * 0.7071 + 0.65)
legend_in <- max(1.45, max_leg_chars * 0.085 + 0.65, max_leg_width_in + 0.65)
y_title_in <- if (nzchar(y_lab)) 0.32 else 0.10
x_title_in <- if (nzchar(x_lab)) 0.36 else 0.10
title_in <- if (nzchar(title)) 0.42 else 0.18
x_rot_label_in <- max_x_width_in * 0.7071 + 0.16
base_plot_margin_in <- 7 / 72
left_extra_in <- max(0, x_rot_label_in + 0.12 - base_plot_margin_in - max_y_width_in - 0.5 * cell_w_in)
pad_w <- 0.30
pad_h <- 0.30
min_width <- left_extra_in + y_axis_in + y_title_in + nc * cell_w_in + legend_in + pad_w
min_height <- max(3.65, x_axis_in + x_title_in + nr * cell_h_in + title_in + pad_h)
width_explicit <- "width_in" %in% user_style_keys
height_explicit <- "height_in" %in% user_style_keys
width_in <- if (width_explicit) base_width else max(base_width, min_width)
height_in <- if (height_explicit) base_height else max(base_height, min_height)
if (width_explicit && width_in < min_width - 1e-6) {
  stop(sprintf("Explicit width_in %.3f is too small; minimum width_in %.3f is required for the matrix, labels, and dual legends", width_in, min_width))
}
if (height_explicit && height_in < min_height - 1e-6) {
  stop(sprintf("Explicit height_in %.3f is too small; minimum height_in %.3f is required for the matrix, labels, and title", height_in, min_height))
}

upper_df <- do.call(rbind, lapply(seq_len(nrow(table)), function(k) {
  data.frame(
    x = table$x[k] + c(-0.5, -0.5, 0.5),
    y = table$y[k] + c(-0.5, 0.5, 0.5),
    id = paste0("u", k),
    correlation = table$correlation[k],
    stringsAsFactors = FALSE
  )
}))
lower_df <- do.call(rbind, lapply(seq_len(nrow(table)), function(k) {
  data.frame(
    x = table$x[k] + c(-0.5, 0.5, 0.5),
    y = table$y[k] + c(-0.5, -0.5, 0.5),
    id = paste0("l", k),
    p_fill = table$p_fill[k],
    stringsAsFactors = FALSE
  )
}))

cor_text <- table
cor_text$label <- format_cor(table$correlation)
cor_text$tx <- table$x - 0.20
cor_text$ty <- table$y + 0.20
p_text <- table
p_text$label <- format_p(p_selected)
p_text$tx <- table$x + 0.20
p_text$ty <- table$y - 0.20
p_text_black <- p_text[p_text$p_fill_norm <= 0.72, , drop = FALSE]
p_text_white <- p_text[p_text$p_fill_norm > 0.72, , drop = FALSE]

plot <- ggplot2::ggplot() +
  ggplot2::geom_polygon(
    data = upper_df,
    ggplot2::aes(x = x, y = y, group = id, fill = correlation),
    color = "#000000", linewidth = line_width
  ) +
  ggplot2::scale_fill_gradient(
    low = "#c79cc3", high = "#ffa288", name = cor_title_wrapped,
    limits = c(-1, 1), breaks = cor_breaks,
    labels = cor_break_labels,
    guide = ggplot2::guide_colorbar(
      barwidth = grid::unit(4.5, "mm"), barheight = grid::unit(24, "mm"), order = 1
    )
  ) +
  ggnewscale::new_scale_fill() +
  ggplot2::geom_polygon(
    data = lower_df,
    ggplot2::aes(x = x, y = y, group = id, fill = p_fill),
    color = "#000000", linewidth = line_width
  ) +
  ggplot2::scale_fill_gradient(
    low = "#FFFAFA", high = "#0475b7", name = p_title_wrapped,
    limits = p_limits, oob = scales::squish, breaks = p_breaks,
    labels = p_break_labels,
    guide = ggplot2::guide_colorbar(
      barwidth = grid::unit(4.5, "mm"), barheight = grid::unit(24, "mm"), order = 2
    )
  ) +
  ggplot2::scale_x_continuous(
    breaks = seq_along(columns), labels = columns,
    limits = c(0.5, nc + 0.5), expand = ggplot2::expansion(add = 0.08)
  ) +
  ggplot2::scale_y_continuous(
    breaks = seq_along(rows), labels = rows,
    limits = c(0.5, nr + 0.5), expand = ggplot2::expansion(add = 0.08)
  ) +
  ggplot2::coord_fixed(ratio = 1 / cell_aspect, clip = "on") +
  ggplot2::labs(title = if (nzchar(title)) title else NULL, x = x_lab, y = y_lab) +
  ggplot2::theme_minimal(base_size = 11) +
  ggplot2::theme(
    panel.grid.major = ggplot2::element_line(color = "#EBEBEB", linewidth = 0.45),
    panel.grid.minor = ggplot2::element_blank(),
    plot.background = ggplot2::element_rect(fill = "#FFFFFF", color = NA),
    panel.background = ggplot2::element_rect(fill = "#FFFFFF", color = NA),
    axis.text.x = ggplot2::element_text(angle = 45, hjust = 1, size = 10, colour = "#333333"),
    axis.text.y = ggplot2::element_text(size = 10, colour = "#333333"),
    axis.title = ggplot2::element_text(colour = "#000000", size = 11),
    axis.title.x = ggplot2::element_text(margin = ggplot2::margin(t = 8)),
    plot.title = ggplot2::element_text(hjust = 0, size = 13, colour = "#000000"),
    legend.position = "right",
    legend.box = "vertical",
    legend.title = ggplot2::element_text(size = 9.5, colour = "#000000", lineheight = 0.9),
    legend.text = ggplot2::element_text(size = 8.5, colour = "#333333"),
    plot.margin = ggplot2::margin(7, 7, 7, 7 + left_extra_in * 72, unit = "pt")
  )

if (show_values) {
  plot <- plot +
    ggplot2::geom_text(data = cor_text, ggplot2::aes(x = tx, y = ty, label = label),
                       color = "#000000", size = cell_text_size) +
    ggplot2::geom_text(data = p_text_black, ggplot2::aes(x = tx, y = ty, label = label),
                       color = "#000000", size = cell_text_size)
  if (nrow(p_text_white) > 0L) {
    plot <- plot + ggplot2::geom_text(data = p_text_white, ggplot2::aes(x = tx, y = ty, label = label),
                                      color = "#FFFFFF", size = cell_text_size)
  }
}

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
