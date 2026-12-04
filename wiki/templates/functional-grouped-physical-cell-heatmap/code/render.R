#!/usr/bin/env Rscript
# ==============================================================================
# Template: functional-grouped-physical-cell-heatmap (Iron Law 7/12 Gold · Pure Canvas)
# Interface: group-feature-matrix (group, feature, value; optional feature_group, orders)
# Native ComplexHeatmap::Heatmap with physical mm-locked cell width/height & explicit value_mode
# ==============================================================================

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
  library(readr)
  library(jsonlite)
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

csv_path <- file.path(data_dir, "group-feature-matrix.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
req_cols <- c("group", "feature", "value")
if (!all(req_cols %in% colnames(df))) {
  stop("Missing required columns in group-feature-matrix.csv: ", paste(setdiff(req_cols, colnames(df)), collapse = ", "))
}
if (nrow(df) == 0L) stop("Input group-feature-matrix.csv has 0 rows.")

df$group   <- as.character(df$group)
df$feature <- as.character(df$feature)
df$value   <- as.numeric(df$value)
if (any(!is.finite(df$value))) stop("Non-finite values in group-feature-matrix.csv.")
dup_k <- duplicated(paste(df$group, df$feature, sep = "\t"))
if (any(dup_k)) stop("Duplicate (group, feature) keys detected in group-feature-matrix.csv: count=", sum(dup_k))

# Deterministic ordering
if ("group_order" %in% colnames(df) && all(is.finite(as.numeric(df$group_order)))) {
  g_df <- unique(df[, c("group", "group_order"), drop = FALSE])
  groups <- g_df$group[order(as.numeric(g_df$group_order))]
} else {
  groups <- unique(df$group)
}
if ("feature_order" %in% colnames(df) && all(is.finite(as.numeric(df$feature_order)))) {
  f_df <- unique(df[, c("feature", "feature_order"), drop = FALSE])
  features <- f_df$feature[order(as.numeric(f_df$feature_order))]
} else {
  features <- unique(df$feature)
}
groups <- unique(groups); features <- unique(features)

mat <- matrix(NA_real_, nrow = length(groups), ncol = length(features), dimnames = list(groups, features))
for (i in seq_len(nrow(df))) {
  mat[df$group[i], df$feature[i]] <- df$value[i]
}

# Explicit display vs row/column standardization mode (NEVER silently double-scale!)
val_mode <- if (!is.null(style$value_mode)) as.character(style$value_mode) else "precomputed"
if (!(val_mode %in% c("precomputed", "row_zscore", "col_zscore"))) {
  stop("Unsupported value_mode: ", val_mode, " (allowed: precomputed, row_zscore, col_zscore)")
}
if (val_mode == "row_zscore") {
  mat <- t(apply(mat, 1, function(v) {
    s <- stats::sd(v, na.rm = TRUE)
    if (!is.finite(s) || s < 1e-12) rep(0, length(v)) else (v - mean(v, na.rm = TRUE)) / s
  }))
} else if (val_mode == "col_zscore") {
  mat <- apply(mat, 2, function(v) {
    s <- stats::sd(v, na.rm = TRUE)
    if (!is.finite(s) || s < 1e-12) rep(0, length(v)) else (v - mean(v, na.rm = TRUE)) / s
  })
}
mat[!is.finite(mat)] <- 0

z_clip <- if (!is.null(style$z_clip)) as.numeric(style$z_clip) else max(1.0, stats::quantile(abs(mat), 0.98, na.rm = TRUE))
if (!is.finite(z_clip) || z_clip <= 0) z_clip <- 1.5
mat_disp <- pmin(pmax(mat, -z_clip), z_clip)

pal3 <- unlist(style$heatmap_palette)
if (length(pal3) != 3L) pal3 <- c("#5B84B1", "#F7F7F7", "#D98A82")
col_fun <- circlize::colorRamp2(c(-z_clip, 0, z_clip), pal3)

cell_w <- if (!is.null(style$cell_width_mm)) as.numeric(style$cell_width_mm) else 7.5
cell_h <- if (!is.null(style$cell_height_mm)) as.numeric(style$cell_height_mm) else 7.5
font_fam <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
rect_col <- if (!is.null(style$rect_border_col)) as.character(style$rect_border_col) else "#FFFFFF"
leg_title <- if (!is.null(style$legend_title)) as.character(style$legend_title) else "Scale expression"

has_fg <- "feature_group" %in% colnames(df) && any(!is.na(df$feature_group) & nzchar(as.character(df$feature_group)))
top_ann <- NULL
col_split <- NULL
if (has_fg) {
  fg_df <- df[!duplicated(df$feature), c("feature", "feature_group"), drop = FALSE]
  fg_vec <- as.character(fg_df$feature_group[match(features, fg_df$feature)])
  fg_vec[is.na(fg_vec) | !nzchar(fg_vec)] <- "Other"
  fg_lvls <- unique(fg_vec)
  col_split <- factor(fg_vec, levels = fg_lvls)
  gpal <- unlist(style$group_palette)
  if (length(gpal) < length(fg_lvls)) gpal <- grDevices::colorRampPalette(c("#9DC591", "#D5D98C", "#E5B486", "#7FA9D6", "#C8A6D6", "#8CC9BE"))(length(fg_lvls))
  fg_wrapped <- vapply(fg_lvls, function(s) paste(strwrap(s, width = 16), collapse = "\n"), character(1))
  top_ann <- ComplexHeatmap::HeatmapAnnotation(
    Category = ComplexHeatmap::anno_block(
      gp = grid::gpar(fill = gpal[seq_along(fg_lvls)], col = "white", lwd = 1.0),
      labels = fg_wrapped,
      labels_gp = grid::gpar(col = "#111111", fontfamily = font_fam, fontface = "bold", fontsize = 6.4),
      height = grid::unit(8.5, "mm")
    )
  )
}

row_fs <- max(6.4, min(8.6, 8.6 - max(0, max(nchar(groups)) - 14) * 0.08))
col_fs <- max(6.2, min(8.2, 8.2 - max(0, max(nchar(features)) - 10) * 0.08))

ht <- ComplexHeatmap::Heatmap(
  mat_disp,
  name = leg_title,
  col = col_fun,
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  width  = grid::unit(ncol(mat_disp) * cell_w, "mm"),
  height = grid::unit(nrow(mat_disp) * cell_h, "mm"),
  rect_gp = grid::gpar(col = rect_col, lwd = 0.9),
  row_names_side = "left",
  row_names_gp = grid::gpar(fontfamily = font_fam, fontface = "bold", fontsize = row_fs, col = "#111111"),
  column_names_rot = 45,
  column_names_gp = grid::gpar(fontfamily = font_fam, fontface = "bold", fontsize = col_fs, col = "#111111"),
  top_annotation = top_ann,
  column_split = col_split,
  column_title = NULL,
  column_gap = grid::unit(1.6, "mm"),
  heatmap_legend_param = list(
    direction = "horizontal",
    title_position = "topcenter",
    title_gp = grid::gpar(fontfamily = font_fam, fontface = "bold", fontsize = 7.8),
    labels_gp = grid::gpar(fontfamily = font_fam, fontface = "bold", fontsize = 7.2),
    legend_width = grid::unit(28, "mm"),
    grid_height = grid::unit(3.2, "mm")
  )
)

# Compute physical canvas size to fit locked mm matrix + labels cleanly
auto_w <- (ncol(mat_disp) * cell_w + 55 + max(nchar(groups)) * 2.2) / 25.4
auto_h <- (nrow(mat_disp) * cell_h + 44 + max(nchar(features)) * 1.4) / 25.4
w_in <- if (!is.null(style$width_in)) max(as.numeric(style$width_in), auto_w) else max(4.8, auto_w)
h_in <- if (!is.null(style$height_in)) max(as.numeric(style$height_in), auto_h) else max(2.8, auto_h)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

draw_ht <- function() {
  ComplexHeatmap::draw(
    ht,
    heatmap_legend_side = "bottom",
    align_heatmap_legend = "heatmap_center",
    padding = grid::unit(c(4, 6, 4, 6), "mm")
  )
}

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white")
draw_ht(); grDevices::dev.off()

grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
draw_ht(); grDevices::dev.off()

grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
draw_ht(); grDevices::dev.off()
