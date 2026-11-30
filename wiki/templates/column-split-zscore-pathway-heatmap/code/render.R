#!/usr/bin/env Rscript
# Template: column-split-zscore-pathway-heatmap (Iron Law 7/8 Gold)
# Interface: render-group-heatmap.csv (supports 1-block PROGENy OR multi-block column_split functional gene Z-score)

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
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

csv_path <- file.path(data_dir, "render-group-heatmap.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("matrix", "feature", "group", "value", "matrix_order", "group_order", "feature_order") %in% colnames(df)))

df$matrix <- as.character(df$matrix)
df$feature <- as.character(df$feature)
df$group <- as.character(df$group)
df$value <- as.numeric(df$value)

row_meta <- df %>% dplyr::distinct(feature, feature_order) %>% dplyr::arrange(feature_order)
col_meta <- df %>% dplyr::distinct(matrix, group, matrix_order, group_order) %>% dplyr::arrange(matrix_order, group_order)
col_meta$col_key <- paste0(col_meta$matrix, "||", col_meta$group)

mat <- matrix(0.0, nrow = nrow(row_meta), ncol = nrow(col_meta),
              dimnames = list(row_meta$feature, col_meta$col_key))
df$col_key <- paste0(df$matrix, "||", df$group)
for (k in seq_len(nrow(df))) {
  mat[df$feature[k], df$col_key[k]] <- df$value[k]
}
colnames(mat) <- col_meta$group

z_clip <- if (!is.null(style$z_clip)) as.numeric(style$z_clip) else 2.5
mat_c <- pmax(pmin(mat, z_clip), -z_clip)
col_fun <- circlize::colorRamp2(c(-z_clip, -z_clip * 0.5, 0, z_clip * 0.5, z_clip),
                                c("#2166AC", "#92C5DE", "#F7F7F7", "#F4A582", "#B2182B"))

n_blocks <- length(unique(col_meta$matrix))
col_split <- if (n_blocks > 1L) factor(col_meta$matrix, levels = unique(col_meta$matrix)) else NULL

nr <- nrow(mat_c); nc <- ncol(mat_c)
max_r <- max(nchar(rownames(mat_c))); max_c <- max(nchar(colnames(mat_c)))
row_fs <- max(5.6, min(7.6, 8.0 - max(0, nr - 14) * 0.08 - max(0, max_r - 20) * 0.05))
col_fs <- max(5.4, min(7.4, 7.8 - max(0, nc - 18) * 0.07 - max(0, max_c - 12) * 0.06))

ht <- ComplexHeatmap::Heatmap(
  mat_c,
  name = if (!is.null(style$legend_title)) as.character(style$legend_title) else "Z-score",
  col = col_fun,
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  column_split = col_split,
  column_gap = grid::unit(if (n_blocks > 1L) 1.6 else 0, "mm"),
  column_title_gp = grid::gpar(fontsize = 7.8, fontface = "bold", col = "#111111"),
  row_names_side = "left",
  row_names_gp = grid::gpar(fontsize = row_fs, col = "#111111"),
  column_names_rot = 90,
  column_names_gp = grid::gpar(fontsize = col_fs, col = "#111111"),
  rect_gp = grid::gpar(col = "#D5D8DC", lwd = 0.45),
  border = "#111111",
  heatmap_legend_param = list(
    title_gp = grid::gpar(fontsize = 7.0, fontface = "bold"),
    labels_gp = grid::gpar(fontsize = 6.4),
    legend_height = grid::unit(2.0, "cm"),
    grid_width = grid::unit(0.28, "cm")
  )
)

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(5.4, min(12.5, 2.0 + max_r * 0.06 + nc * 0.24))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.6, min(8.8, 1.5 + max_c * 0.055 + nr * 0.23))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

draw_fn <- function() ComplexHeatmap::draw(ht, heatmap_legend_side = "right", padding = grid::unit(c(4, 6, 5, 4), "mm"))
png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); draw_fn(); dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); draw_fn(); dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); draw_fn(); dev.off()
