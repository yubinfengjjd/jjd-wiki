#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel G (Atomic Panel Script)
# Native Package: ComplexHeatmap::Heatmap (L2) — infercnvpy Full-Chromosome CNV
# Physical Size : 6.20 x 4.20 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig02", "fig02_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

cnv_raw <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_infercnv_matrix.tsv"), data.table = FALSE)
cnv_chr <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_infercnv_col_chr.tsv"), data.table = FALSE)
stopifnot(nrow(cnv_raw) > 50, nrow(cnv_chr) > 20)

grp_order <- c("B cell", "T cell", sort(setdiff(unique(cnv_raw$group), c("B cell", "T cell"))))
cnv_raw$group <- factor(cnv_raw$group, levels = grp_order)
cnv_raw <- cnv_raw[order(cnv_raw$group), ]

cnv_mat <- as.matrix(cnv_raw[, -(1:2), drop = FALSE])
storage.mode(cnv_mat) <- "numeric"
assert_matrix_nonconstant(cnv_mat, "Fig2G CNV")

q_lim <- as.numeric(stats::quantile(abs(cnv_mat), 0.985, na.rm = TRUE))
if (!is.finite(q_lim) || q_lim < 0.05) q_lim <- 0.25
cnv_min <- min(cnv_mat, na.rm = TRUE)
cnv_max <- max(cnv_mat, na.rm = TRUE)
pm_sym  <- intToUtf8(0x00B1L)
min_sym <- intToUtf8(0x2212L)

chr_levels <- paste0("chr", 1:22)
chr_vec <- factor(cnv_chr$chromosome, levels = chr_levels)
# Alternate odd/even chr labels cleanly to avoid right-end crowding (chr 19-22)
chr_num_lbl <- ifelse(1:22 %in% c(19, 21), "", as.character(1:22))

pal_grp <- c("B cell" = "#409079", "T cell" = "#425785", W2_PAL_EPI_CLUSTERS)
row_lbl <- ifelse(grp_order == "C11", "", ifelse(grp_order == "C12", "C11-12", grp_order))

ha_left <- ComplexHeatmap::rowAnnotation(
  Cluster = cnv_raw$group,
  col = list(Cluster = pal_grp),
  show_legend = FALSE, show_annotation_name = FALSE,
  simple_anno_size = grid::unit(2.8, "mm")
)

ht_2g <- ComplexHeatmap::Heatmap(
  cnv_mat,
  name = "CNV",
  col = circlize::colorRamp2(c(-q_lim, 0, q_lim), c("#214D86", "#FFFFFF", "#B5242B")),
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  row_split = cnv_raw$group,
  row_title = row_lbl,
  row_title_rot = 0,
  row_title_gp = grid::gpar(fontsize = 6.0, fontface = "bold", col = TOKEN_INK_PRIMARY),
  row_gap = grid::unit(0.65, "mm"),
  column_split = chr_vec,
  column_title = chr_num_lbl,
  column_title_side = "top",
  column_title_gp = grid::gpar(fontsize = 6.2, col = TOKEN_INK_PRIMARY),
  column_gap = grid::unit(0.30, "mm"),
  border = TOKEN_BORDER_BLACK,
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
    title_gp = grid::gpar(fontsize = 6.8, fontface = "bold", col = TOKEN_INK_PRIMARY),
    labels_gp = grid::gpar(fontsize = 6.0, col = TOKEN_INK_PRIMARY),
    legend_width = grid::unit(3.8, "cm"),
    grid_height = grid::unit(2.6, "mm"),
    border = TOKEN_BORDER_BLACK
  ),
  use_raster = TRUE, raster_quality = 2
)

draw_fig02_G <- function() {
  ComplexHeatmap::draw(
    ht_2g,
    heatmap_legend_side = "top",
    column_title = "Genomic Region (Chromosome)",
    column_title_side = "bottom",
    column_title_gp = grid::gpar(fontsize = 6.8, fontface = "bold", col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY),
    padding = grid::unit(c(4, 3, 4, 3), "mm")
  )
}

export_panel_draw(draw_fig02_G, "fig02", "G", width_in = 6.20, height_in = 4.20, dpi = 300L)
rm(list = ls()); gc()
