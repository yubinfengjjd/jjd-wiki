#!/usr/bin/env Rscript
# ==============================================================================
# Template: infercnv-chromosome-heatmap (Iron Law 7 Gold)
# Interface: cnv-chromosome-matrix (cell_id, group, is_reference, window_id, chr, pos, cnv_value)
# Full-chromosome ComplexHeatmap with top reference rows, chr1-22 splits & q98.5 diverging scale
# ==============================================================================

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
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

csv_path <- file.path(data_dir, "cnv-chromosome-matrix.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
req_cols <- c("cell_id", "group", "is_reference", "window_id", "chr", "pos", "cnv_value")
stopifnot(all(req_cols %in% colnames(df)))

df$cell_id   <- as.character(df$cell_id)
df$group     <- as.character(df$group)
df$is_ref    <- toupper(as.character(df$is_reference)) %in% c("TRUE", "T", "1", "YES")
df$window_id <- as.character(df$window_id)
df$chr_num   <- suppressWarnings(as.integer(gsub("^chr", "", as.character(df$chr), ignore.case = TRUE)))
df$chr_clean <- ifelse(is.na(df$chr_num), as.character(df$chr), paste0("chr", df$chr_num))
df$pos       <- as.numeric(df$pos)
df$cnv_value <- as.numeric(df$cnv_value)
df <- df[is.finite(df$cnv_value), , drop = FALSE]
stopifnot(nrow(df) > 0L)

# Order chromosomes naturally (chr1..chr22, then non-numeric) and windows by pos within chr
win_meta <- df %>%
  dplyr::distinct(window_id, .keep_all = TRUE) %>%
  dplyr::arrange(is.na(chr_num), chr_num, chr_clean, pos, window_id)
chr_ord <- unique(win_meta$chr_clean)
chr_split <- factor(win_meta$chr_clean, levels = chr_ord)
chr_lbls  <- gsub("^chr", "", chr_ord, ignore.case = TRUE)

# Order cells: reference groups first, then test/malignant groups
cell_meta <- df %>%
  dplyr::distinct(cell_id, .keep_all = TRUE) %>%
  dplyr::arrange(dplyr::desc(is_ref), group, cell_id)
grp_ord <- unique(cell_meta$group)
row_split <- factor(cell_meta$group, levels = grp_ord)

wide_df <- df %>%
  dplyr::group_by(cell_id, window_id) %>%
  dplyr::summarise(cnv_value = mean(cnv_value, na.rm = TRUE), .groups = "drop") %>%
  tidyr::pivot_wider(names_from = window_id, values_from = cnv_value, values_fill = 0.0)

mat <- as.matrix(wide_df[match(cell_meta$cell_id, wide_df$cell_id), win_meta$window_id, drop = FALSE])
rownames(mat) <- cell_meta$cell_id

q_lim <- as.numeric(stats::quantile(abs(mat), 0.985, na.rm = TRUE))
if (!is.finite(q_lim) || q_lim < 0.02) q_lim <- max(0.05, max(abs(mat), na.rm = TRUE))
min_sym <- "\u2212"

# Distinct left annotation colors (cool tones for ref, warm/saturated for test clusters)
ref_grps  <- unique(cell_meta$group[cell_meta$is_ref])
test_grps <- setdiff(grp_ord, ref_grps)
ref_pal   <- setNames(rep(c("#78A9C6", "#4A78A0", "#95C1B5"), length.out = length(ref_grps)), ref_grps)
test_pal  <- setNames(rep(c("#E5854B", "#C75240", "#8C6BB1", "#59A17A", "#D9A84E", "#4A9AB5",
                            "#A62B35", "#6B7C93", "#B2DB87", "#C04851", "#2C5282", "#D97B48"),
                          length.out = length(test_grps)), test_grps)
pal_grp   <- c(ref_pal, test_pal)[grp_ord]

ha_left <- ComplexHeatmap::rowAnnotation(
  Cluster = row_split,
  col = list(Cluster = pal_grp),
  show_legend = FALSE,
  show_annotation_name = FALSE,
  simple_anno_size = grid::unit(2.6, "mm")
)

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 6.8
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 4.6
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
max_g_ch <- max(nchar(grp_ord))
r_fs <- max(5.8, min(7.6, 7.2 - max(0, length(grp_ord) - 10) * 0.12 - max(0, max_g_ch - 10) * 0.08))
c_fs <- max(5.5, min(7.2, 6.8 - max(0, length(chr_ord) - 16) * 0.08))

ht <- ComplexHeatmap::Heatmap(
  mat,
  name = "CNV",
  col = circlize::colorRamp2(c(-q_lim, 0, q_lim), c("#214D86", "#FFFFFF", "#B5242B")),
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  row_split = row_split,
  row_title_rot = 0,
  row_title_gp = grid::gpar(fontsize = r_fs, fontface = "bold", col = "#111111"),
  row_gap = grid::unit(0.8, "mm"),
  column_split = chr_split,
  column_title = chr_lbls,
  column_title_side = "top",
  column_title_gp = grid::gpar(fontsize = c_fs, col = "#111111"),
  column_gap = grid::unit(0.55, "mm"),
  border = TRUE,
  border_gp = grid::gpar(col = "#555555", lwd = 0.65),
  show_row_names = FALSE,
  show_column_names = FALSE,
  left_annotation = ha_left,
  show_heatmap_legend = TRUE,
  heatmap_legend_param = list(
    title = "Inferred CNV",
    at = c(-q_lim, 0, q_lim),
    labels = c(sprintf("%s%.3f (loss)", min_sym, q_lim), "0 (ref)", sprintf("+%.3f (gain)", q_lim)),
    direction = "horizontal",
    title_position = "topcenter",
    title_gp = grid::gpar(fontsize = 7.4, fontface = "bold", col = "#111111"),
    labels_gp = grid::gpar(fontsize = 6.6, col = "#111111"),
    legend_width = grid::unit(4.2, "cm"),
    grid_height = grid::unit(2.8, "mm"),
    border = "#111111"
  ),
  use_raster = TRUE,
  raster_quality = 2
)

draw_fn <- function() {
  ComplexHeatmap::draw(
    ht,
    heatmap_legend_side = "top",
    column_title = "Genomic Region (Chromosome)",
    column_title_side = "bottom",
    column_title_gp = grid::gpar(fontsize = 7.8, fontface = "bold", col = "#111111", fontfamily = "sans"),
    padding = grid::unit(c(4, 4, 4, 4), "mm")
  )
}

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white", type = "cairo")
draw_fn(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
draw_fn(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
draw_fn(); grDevices::dev.off()
