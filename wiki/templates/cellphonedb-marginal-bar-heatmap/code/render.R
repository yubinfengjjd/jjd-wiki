#!/usr/bin/env Rscript
# Template: cellphonedb-marginal-bar-heatmap (Iron Law 7/8 Gold)
# Interface: celltype-interaction-count-matrix.csv (sender, receiver, interaction_count, [sender_lineage, receiver_lineage])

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

csv_path <- file.path(data_dir, "celltype-interaction-count-matrix.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("sender", "receiver", "interaction_count") %in% colnames(df)))
df$sender <- as.character(df$sender); df$receiver <- as.character(df$receiver)
df$interaction_count <- as.numeric(df$interaction_count)
stopifnot(all(is.finite(df$interaction_count) & df$interaction_count >= 0))

r_ord <- unique(df$sender); c_ord <- unique(df$receiver)
mat <- matrix(0.0, nrow = length(r_ord), ncol = length(c_ord), dimnames = list(r_ord, c_ord))
for (k in seq_len(nrow(df))) mat[df$sender[k], df$receiver[k]] <- df$interaction_count[k]

col_sums <- colSums(mat); row_sums <- rowSums(mat)
use_k <- max(c(col_sums, row_sums)) >= 1000
div_fac <- if (use_k) 1000 else 1
bar_unit <- if (use_k) "Total interactions (x10^3)" else "Total interactions"

col_split <- NULL
if ("receiver_lineage" %in% colnames(df) && any(!is.na(df$receiver_lineage) & nzchar(as.character(df$receiver_lineage)))) {
  lin_map <- df %>% dplyr::distinct(receiver, receiver_lineage)
  lin_vec <- setNames(as.character(lin_map$receiver_lineage), as.character(lin_map$receiver))[c_ord]
  if (length(unique(lin_vec)) > 1L) col_split <- factor(lin_vec, levels = unique(lin_vec))
}

top_ha <- ComplexHeatmap::HeatmapAnnotation(
  Total = ComplexHeatmap::anno_barplot(col_sums / div_fac, gp = grid::gpar(fill = "#595959", col = "#333333", lwd = 0.4),
                                       border = FALSE, axis_param = list(gp = grid::gpar(fontsize = 6.2))),
  annotation_name_side = "left",
  annotation_name_gp = grid::gpar(fontsize = 6.8, fontface = "bold"),
  height = grid::unit(1.15, "cm")
)
right_ha <- ComplexHeatmap::rowAnnotation(
  Total = ComplexHeatmap::anno_barplot(row_sums / div_fac, gp = grid::gpar(fill = "#595959", col = "#333333", lwd = 0.4),
                                       border = FALSE, axis_param = list(gp = grid::gpar(fontsize = 6.2))),
  annotation_name_gp = grid::gpar(fontsize = 6.8, fontface = "bold"),
  width = grid::unit(1.25, "cm")
)

vmax <- max(mat, 1)
col_fun <- circlize::colorRamp2(c(0, vmax * 0.35, vmax * 0.70, vmax), c("#3F51B5", "#C5CAE9", "#FDBB84", "#D95F02"))

nr <- nrow(mat); nc <- ncol(mat)
max_r <- max(nchar(r_ord)); max_c <- max(nchar(c_ord))
row_fs <- max(5.8, min(7.6, 8.0 - max(0, nr - 12) * 0.08))
col_fs <- max(5.2, min(7.2, 7.6 - max(0, nc - 18) * 0.06 - max(0, max_c - 14) * 0.06))

ht <- ComplexHeatmap::Heatmap(
  mat, name = "Interactions", col = col_fun,
  cluster_rows = FALSE, cluster_columns = FALSE,
  column_split = col_split,
  column_gap = grid::unit(if (!is.null(col_split)) 1.5 else 0, "mm"),
  column_title_side = "bottom",
  column_title_gp = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111"),
  top_annotation = top_ha, right_annotation = right_ha,
  row_names_side = "right",
  row_names_gp = grid::gpar(fontsize = row_fs, col = "#111111"),
  column_names_rot = 90,
  column_names_gp = grid::gpar(fontsize = col_fs, col = "#111111"),
  rect_gp = grid::gpar(col = "#FFFFFF", lwd = 0.55),
  heatmap_legend_param = list(title = "Interactions", title_gp = grid::gpar(fontsize = 7.0, fontface = "bold"),
                              labels_gp = grid::gpar(fontsize = 6.4), legend_height = grid::unit(2.0, "cm"), grid_width = grid::unit(0.28, "cm"))
)

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.4, min(12.5, 2.8 + max_r * 0.06 + nc * 0.22))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.2, min(8.6, 2.2 + max_c * 0.055 + nr * 0.24))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

draw_fn <- function() ComplexHeatmap::draw(ht, heatmap_legend_side = "right", padding = grid::unit(c(4, 5, 5, 5), "mm"))
png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); draw_fn(); dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); draw_fn(); dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); draw_fn(); dev.off()
