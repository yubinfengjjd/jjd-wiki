#!/usr/bin/env Rscript
# Template: consensus-cluster-matrix-heatmap (Iron Law 7/8 Gold)
# Interface: render-correlation-heatmap.csv (precomputed square consensus matrix in long form)

suppressPackageStartupMessages({
  library(pheatmap)
  library(grid)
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
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
user_style_keys <- character(0)
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) {
    style[[k]] <- ov[[k]]
    user_style_keys <- c(user_style_keys, k)
  }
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
as_logical <- function(x, default = FALSE) {
  if (is.null(x) || length(x) == 0L) return(default)
  x <- x[1]
  if (is.logical(x)) return(isTRUE(x))
  if (is.character(x)) return(tolower(x) %in% c("true", "t", "1", "yes"))
  if (is.numeric(x)) return(x != 0)
  default
}

render_with_device <- function(open_device, path, draw_fn) {
  open_device(path)
  tryCatch(draw_fn(), finally = grDevices::dev.off())
  invisible(TRUE)
}

read_input_csv <- function(path) {
  if (!file.exists(path)) stop("Missing input table: render-correlation-heatmap.csv")
  header_line <- readLines(path, n = 1L, warn = FALSE, encoding = "UTF-8")
  if (length(header_line) == 0L || !nzchar(header_line)) stop("Input CSV has no header")
  header_probe <- utils::read.csv(text = header_line, check.names = FALSE, stringsAsFactors = FALSE, colClasses = "character", na.strings = character())
  raw_names <- trimws(names(header_probe))
  if (any(!nzchar(raw_names))) stop("Input CSV contains empty column names")
  if (anyDuplicated(raw_names) > 0L) {
    dup <- unique(raw_names[duplicated(raw_names)])
    stop("Duplicate column names are not allowed: ", paste(dup, collapse = ", "))
  }
  utils::read.csv(path, check.names = FALSE, stringsAsFactors = FALSE, colClasses = "character", na.strings = character())
}

is_blank <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))

csv_path <- file.path(data_dir, "render-correlation-heatmap.csv")
df <- read_input_csv(csv_path)
required_cols <- c("row", "column", "similarity", "row_group", "column_group", "row_order", "column_order")
missing_cols <- setdiff(required_cols, colnames(df))
if (length(missing_cols) > 0L) stop("Missing required columns: ", paste(missing_cols, collapse = ", "))
if (nrow(df) == 0L) stop("Input table contains zero data rows")

df$row <- trimws(as.character(df$row))
df$column <- trimws(as.character(df$column))
df$row_group <- trimws(as.character(df$row_group))
df$column_group <- trimws(as.character(df$column_group))
if (any(is_blank(df$row))) stop("row must be non-blank")
if (any(is_blank(df$column))) stop("column must be non-blank")
if (any(is_blank(df$row_group))) stop("row_group must be non-blank")
if (any(is_blank(df$column_group))) stop("column_group must be non-blank")

sim_raw <- trimws(as.character(df$similarity))
if (any(is_blank(sim_raw))) stop("similarity must be non-blank finite numeric values inside [0, 1]")
similarity <- suppressWarnings(as.numeric(sim_raw))
if (any(is.na(similarity) | !is.finite(similarity))) {
  stop("similarity must contain only finite numeric values")
}
range_tol <- 1e-6
if (any(similarity < -range_tol | similarity > 1 + range_tol)) {
  stop("similarity is outside the consensus-matrix range [0, 1]")
}
df$similarity <- pmin(pmax(similarity, 0), 1)
if (anyDuplicated(df[c("row", "column")]) > 0L) stop("Duplicate (row, column) keys are not allowed")

row_entities <- unique(df$row)
column_entities <- unique(df$column)
if (length(row_entities) != length(column_entities) || !setequal(row_entities, column_entities)) {
  stop("row and column labels do not form the same square matrix entity set")
}
if (length(row_entities) == 0L) stop("Consensus matrix contains zero entities")

mat <- matrix(NA_real_, nrow = length(row_entities), ncol = length(column_entities),
              dimnames = list(row_entities, column_entities))
mat[cbind(match(df$row, row_entities), match(df$column, column_entities))] <- df$similarity
if (anyNA(mat)) stop("Input does not contain the complete square row-by-column matrix")
sym_diff <- max(abs(mat - t(mat)))
if (!is.finite(sym_diff) || sym_diff > 1e-6) {
  stop("Consensus matrix is not symmetric within numeric tolerance")
}

extract_meta <- function(df, entity_col, group_col, order_col, label) {
  entity <- trimws(as.character(df[[entity_col]]))
  group <- trimws(as.character(df[[group_col]]))
  raw_order <- trimws(as.character(df[[order_col]]))
  if (any(is_blank(raw_order))) {
    stop(order_col, " must be non-blank, finite numeric and strictly unique for every entity")
  }
  order_num_all <- suppressWarnings(as.numeric(raw_order))
  if (any(is.na(order_num_all) | !is.finite(order_num_all))) {
    stop(order_col, " must be non-blank, finite numeric and strictly unique for every entity")
  }
  meta <- unique(data.frame(entity = entity, group = group, order_num = order_num_all, stringsAsFactors = FALSE))
  counts <- table(meta$entity)
  inconsistent <- names(counts[counts > 1L])
  if (length(inconsistent) > 0L) {
    stop(label, " metadata are inconsistent for: ", paste(utils::head(inconsistent, 5), collapse = ", "))
  }
  if (anyDuplicated(meta$order_num) > 0L) {
    stop(order_col, " values must be strictly unique across entities; duplicate or tied order values are not allowed")
  }
  meta <- meta[order(meta$order_num), , drop = FALSE]
  rownames(meta) <- NULL
  meta
}

row_meta <- extract_meta(df, "row", "row_group", "row_order", "row_group/row_order")
column_meta <- extract_meta(df, "column", "column_group", "column_order", "column_group/column_order")
entities_sorted <- row_meta$entity
row_group_lookup <- stats::setNames(row_meta$group, row_meta$entity)
column_group_lookup <- stats::setNames(column_meta$group, column_meta$entity)
row_order_lookup <- stats::setNames(row_meta$order_num, row_meta$entity)
column_order_lookup <- stats::setNames(column_meta$order_num, column_meta$entity)
if (any(row_group_lookup[entities_sorted] != column_group_lookup[entities_sorted])) {
  stop("row_group and column_group disagree for one or more matrix entities")
}
order_delta <- abs(row_order_lookup[entities_sorted] - column_order_lookup[entities_sorted])
if (any(!is.finite(order_delta) | order_delta > 1e-10)) {
  stop("row_order and column_order must agree per entity for a symmetric consensus matrix")
}
if (!identical(row_meta$entity, column_meta$entity)) {
  stop("row_order and column_order do not define the same symmetric permutation")
}

ordered_ids <- row_meta$entity
mat_ord <- mat[ordered_ids, ordered_ids, drop = FALSE]
row_groups <- row_group_lookup[ordered_ids]
column_groups <- column_group_lookup[ordered_ids]
n <- nrow(mat_ord)

show_gaps <- as_logical(style_scalar("show_gaps", TRUE), TRUE)
if (show_gaps) {
  row_runs <- rle(row_groups)$values
  column_runs <- rle(column_groups)$values
  if (anyDuplicated(row_runs) > 0L || anyDuplicated(column_runs) > 0L) {
    stop("input order splits group(s) into non-contiguous runs; reorder upstream or set style$show_gaps to false instead of silently re-sorting")
  }
}
group_levels <- unique(row_groups)
row_grp_factor <- factor(row_groups, levels = group_levels)
col_grp_factor <- factor(column_groups, levels = group_levels)
group_gaps <- which(utils::head(row_groups, -1L) != utils::tail(row_groups, -1L))
if (!show_gaps || length(group_gaps) == 0L) group_gaps <- NULL

show_sample_names_style <- style_scalar("show_sample_names", NULL)
show_sample_names <- if (is.null(show_sample_names_style)) n <= 24 else as_logical(show_sample_names_style, n <= 24)
name_fontsize <- max(4.8, min(7.2, 8.2 - n * 0.055))

default_heatmap_palette <- c("#FFFFFF", "#0072B2")
heat_pal <- style_vector("heatmap_palette", default_heatmap_palette)
if (length(heat_pal) < 2L) stop("style$heatmap_palette requires at least two colors")
heat_colors <- grDevices::colorRampPalette(heat_pal)(100)

default_group_palette <- c("#FF6F61", "#92A8D1", "#88B04B", "#EFC050", "#955251", "#45B8AC", "#5B5EA6", "#DD4124")
group_pal <- style_vector("group_palette", default_group_palette)
if (length(group_levels) > length(group_pal)) {
  group_pal <- c(group_pal, grDevices::hcl.colors(length(group_levels) - length(group_pal), palette = "Dark 3"))
}
group_colors <- stats::setNames(group_pal[seq_along(group_levels)], group_levels)

annotation_title <- as.character(style_scalar("annotation_title", "Subtype"))
if (!nzchar(annotation_title)) stop("style$annotation_title must be non-empty")
annotation_col <- data.frame(.subtype = col_grp_factor, row.names = colnames(mat_ord), check.names = FALSE)
names(annotation_col) <- annotation_title
annotation_colors <- list(group_colors)
names(annotation_colors) <- annotation_title

border_style <- style_scalar("border_color", NULL)
border_color <- if (is.null(border_style)) {
  if (n > 20) NA_character_ else "#E6EEF5"
} else {
  border_text <- as.character(border_style)
  if (!nzchar(border_text) || tolower(border_text) %in% c("na", "none", "null")) NA_character_ else border_text
}

title_style <- style_scalar("title", NULL)
title_str <- if (is.null(title_style)) {
  sprintf("Consensus Matrix (K=%d)", length(group_levels))
} else {
  as.character(title_style)
}
main_arg <- if (nzchar(title_str)) title_str else NA_character_

required_name_mat_in <- if (show_sample_names) n * (name_fontsize * 1.25 / 72) else 0
base_mat_in <- if (n <= 50) 4.6 else 5.8
mat_in <- max(4.2, min(10.5, max(base_mat_in, required_name_mat_in)))
cell_pt <- mat_in * 72 / n

pheatmap_args <- list(
  mat = mat_ord,
  color = heat_colors,
  breaks = seq(0, 1, length.out = 101),
  cluster_rows = FALSE,
  cluster_cols = FALSE,
  show_rownames = show_sample_names,
  show_colnames = show_sample_names,
  annotation_col = annotation_col,
  annotation_colors = annotation_colors,
  annotation_names_col = FALSE,
  annotation_names_row = FALSE,
  annotation_legend = TRUE,
  border_color = border_color,
  gaps_row = group_gaps,
  gaps_col = group_gaps,
  legend_breaks = seq(0, 1, by = 0.2),
  legend_labels = c("0", "0.2", "0.4", "0.6", "0.8", "1"),
  main = main_arg,
  fontsize = 11,
  fontsize_row = name_fontsize,
  fontsize_col = name_fontsize,
  angle_col = "270",
  cellwidth = cell_pt,
  cellheight = cell_pt,
  silent = TRUE
)
ph <- do.call(pheatmap::pheatmap, pheatmap_args)

measure_unit_in <- function(u, horizontal = TRUE) {
  if (horizontal) {
    grid::convertWidth(u, "inches", valueOnly = TRUE)
  } else {
    grid::convertHeight(u, "inches", valueOnly = TRUE)
  }
}
measure_gtable_in <- function(gt) {
  ws <- vapply(gt$widths, measure_unit_in, numeric(1), horizontal = TRUE)
  hs <- vapply(gt$heights, measure_unit_in, numeric(1), horizontal = FALSE)
  if (any(!is.finite(ws)) || any(!is.finite(hs))) stop("Cannot measure rendered heatmap layout for adaptive sizing")
  c(sum(ws), sum(hs))
}
measured <- measure_gtable_in(ph$gtable)

mat_width_in <- n * cell_pt / 72 + (if (is.null(group_gaps)) 0L else length(group_gaps)) * 4 / 72
title_extra <- 0
if (!is.na(main_arg)) {
  title_grob <- grid::textGrob(main_arg, gp = grid::gpar(fontsize = 1.3 * 11, fontface = "bold"))
  title_width <- grid::convertWidth(grid::grobWidth(title_grob), "inches", valueOnly = TRUE)
  title_extra <- max(0, title_width - mat_width_in)
}
fit_margin <- 0.04
min_safe_w <- measured[1] + title_extra + fit_margin
min_safe_h <- measured[2] + fit_margin

width_style <- style_scalar("width_in", NULL)
height_style <- style_scalar("height_in", NULL)
w_adaptive <- is.null(width_style)
h_adaptive <- is.null(height_style)
w_in <- if (w_adaptive) max(6.2, min_safe_w) else as.numeric(width_style)
h_in <- if (h_adaptive) max(5.8, min_safe_h) else as.numeric(height_style)
dpi_val <- as.integer(style_scalar("dpi", 300))
if (!is.finite(w_in) || w_in <= 0) stop("style$width_in must be a positive finite number")
if (!is.finite(h_in) || h_in <= 0) stop("style$height_in must be a positive finite number")
if (!is.finite(dpi_val) || dpi_val < 72) stop("style$dpi must be a finite integer >= 72")
if (!w_adaptive && w_in < min_safe_w - 1e-8) {
  stop(sprintf("style$width_in %.3f is smaller than the minimum required width_in %.3f inches for the matrix, annotations, legends and labels", w_in, min_safe_w))
}
if (!h_adaptive && h_in < min_safe_h - 1e-8) {
  stop(sprintf("style$height_in %.3f is smaller than the minimum required height_in %.3f inches for the matrix, annotations, legends and labels", h_in, min_safe_h))
}


draw_fn <- function() {
  grid::grid.newpage()
  grid::grid.draw(ph$gtable)
}

render_with_device(
  function(path) grDevices::png(path, width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"),
  file.path(out_dir, "figure.png"), draw_fn
)
render_with_device(
  function(path) grDevices::cairo_pdf(path, width = w_in, height = h_in, bg = "white"),
  file.path(out_dir, "figure.pdf"), draw_fn
)
render_with_device(
  function(path) grDevices::svg(path, width = w_in, height = h_in, bg = "white"),
  file.path(out_dir, "figure.svg"), draw_fn
)
