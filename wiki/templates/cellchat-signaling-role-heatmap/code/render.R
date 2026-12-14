#!/usr/bin/env Rscript

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
source(file.path(tpl_root, "code", "rwiki_table.R"))
data_dir <- get_arg("--data")
out_dir <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) style[[k]] <- ov[[k]]
}
num <- function(x, default) if (is.null(x)) default else as.numeric(x)

csv_path <- file.path(data_dir, "cellchat-signaling-role-table.csv")
if (!file.exists(csv_path)) stop("missing cellchat-signaling-role-table.csv")
req <- c("pathway", "cell_type", "role", "strength")
df <- rwiki_read_table(csv_path, req, c("pathway", "cell_type", "role"))
df$strength <- rwiki_check_finite_range(df$strength, "strength", min = 0)
df$role <- tolower(df$role)
if (!all(df$role %in% c("outgoing", "incoming"))) stop("role must be outgoing or incoming")
if (anyDuplicated(df[c("pathway", "cell_type", "role")])) stop("(pathway, cell_type, role) must be unique")
if ("cell_type_order" %in% names(df)) df$cell_type_order <- rwiki_check_int_order(df$cell_type_order, "cell_type_order")
if ("pathway_order" %in% names(df)) df$pathway_order <- rwiki_check_int_order(df$pathway_order, "pathway_order")

ct_ord <- unique(df$cell_type)
if ("cell_type_order" %in% names(df)) {
  ct_score <- tapply(df$cell_type_order, df$cell_type, min)
  ct_ord <- names(ct_score)[order(ct_score, names(ct_score))]
}
total_by_pw <- tapply(df$strength, df$pathway, sum)
pw_ord <- names(total_by_pw)[order(-total_by_pw, names(total_by_pw))]
if ("pathway_order" %in% names(df)) {
  po <- tapply(df$pathway_order, df$pathway, min)
  pw_ord <- intersect(names(po)[order(po, names(po))], pw_ord)
}
make_mat <- function(role_name) {
  mat <- matrix(0, nrow = length(pw_ord), ncol = length(ct_ord), dimnames = list(pw_ord, ct_ord))
  sub <- df[df$role == role_name, , drop = FALSE]
  for (k in seq_len(nrow(sub))) mat[sub$pathway[k], sub$cell_type[k]] <- sub$strength[k]
  mat
}
mat_out <- make_mat("outgoing")
mat_in <- make_mat("incoming")
norm_rows <- function(mat) {
  out <- mat
  for (i in seq_len(nrow(mat))) {
    mx <- max(mat[i, ], na.rm = TRUE)
    out[i, ] <- if (is.finite(mx) && mx > 0) mat[i, ] / mx else NA_real_
  }
  out[out == 0] <- NA_real_
  out
}
rel_out <- norm_rows(mat_out)
rel_in <- norm_rows(mat_in)

cellchat_cols <- c("#E41A1C", "#377EB8", "#4DAF4A", "#984EA3", "#F29403", "#F781BF", "#BC9DCC", "#A65628", "#54B0E4", "#222F75", "#1B9E77", "#B2DF8A")
ct_pal <- stats::setNames(rep(cellchat_cols, length.out = length(ct_ord)), ct_ord)
buGn <- grDevices::colorRampPalette(RColorBrewer::brewer.pal(9, "BuGn"))(100)
rel_col <- circlize::colorRamp2(seq(0, 1, length.out = length(buGn)), buGn)
row_bars_out <- rowSums(mat_out)
row_bars_in <- rowSums(mat_in)
col_bars_out <- colSums(mat_out)
col_bars_in <- colSums(mat_in)

make_ht <- function(mat, rel, title, col_tot, row_tot, show_names) {
  top_ha <- ComplexHeatmap::HeatmapAnnotation(
    Total = ComplexHeatmap::anno_barplot(col_tot, gp = grid::gpar(fill = unname(ct_pal[colnames(mat)]), col = NA), border = FALSE, axis_param = list(gp = grid::gpar(fontsize = 6.0))),
    annotation_name_side = "left", annotation_name_gp = grid::gpar(fontsize = 6.8, fontface = "bold"), height = grid::unit(1.0, "cm"), show_legend = FALSE
  )
  right_ha <- ComplexHeatmap::rowAnnotation(
    Total = ComplexHeatmap::anno_barplot(row_tot, gp = grid::gpar(fill = "#808080", col = "#111111", lwd = 0.35), border = FALSE, axis_param = list(gp = grid::gpar(fontsize = 6.0))),
    annotation_name_gp = grid::gpar(fontsize = 6.8, fontface = "bold"), width = grid::unit(1.15, "cm"), show_legend = FALSE
  )
  bottom_ha <- ComplexHeatmap::HeatmapAnnotation(
    Cells = factor(colnames(mat), levels = ct_ord), col = list(Cells = ct_pal), show_legend = FALSE, show_annotation_name = FALSE,
    annotation_name_side = "left", annotation_name_gp = grid::gpar(fontsize = 6.8, fontface = "bold"), simple_anno_size = grid::unit(0.28, "cm")
  )
  ComplexHeatmap::Heatmap(
    rel, name = ifelse(identical(title, "Outgoing signaling patterns"), "Relative strength", "Incoming relative strength"), col = rel_col, na_col = "white",
    cluster_rows = FALSE, cluster_columns = FALSE,
    column_title = title, column_title_gp = grid::gpar(fontsize = 9, fontface = "bold"),
    top_annotation = top_ha, right_annotation = right_ha, bottom_annotation = bottom_ha,
    show_row_names = show_names, row_names_side = "left", row_names_gp = grid::gpar(fontsize = 7.0),
    column_names_rot = 90, column_names_gp = grid::gpar(fontsize = 6.7),
    rect_gp = grid::gpar(col = NA), show_heatmap_legend = identical(title, "Outgoing signaling patterns"),
    heatmap_legend_param = list(title = "Relative strength", title_position = "leftcenter-rot", legend_height = grid::unit(2.8, "cm"), grid_width = grid::unit(0.32, "cm"), title_gp = grid::gpar(fontsize = 7.3, fontface = "bold"), labels_gp = grid::gpar(fontsize = 6.6))
  )
}
ht1 <- make_ht(mat_out, rel_out, "Outgoing signaling patterns", col_bars_out, row_bars_out, TRUE)
ht2 <- make_ht(mat_in, rel_in, "Incoming signaling patterns", col_bars_in, row_bars_in, FALSE)
ht_list <- ht1 + ht2

n_pw <- length(pw_ord); n_ct <- length(ct_ord); max_pw <- max(nchar(pw_ord), 8); max_ct <- max(nchar(ct_ord), 8)
if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 6.4) stop("width_in is too small")
} else w_in <- max(8.8, min(13.8, 4.8 + n_ct * 0.36 + max_pw * 0.07 + max_ct * 0.025))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 4.5) stop("height_in is too small")
} else h_in <- max(5.2, min(10.8, 2.4 + n_pw * 0.27 + max_ct * 0.035))
dpi_val <- as.integer(num(style$dpi, 300))

draw_ht <- function() ComplexHeatmap::draw(ht_list, heatmap_legend_side = "right", padding = grid::unit(c(4, 8, 7, 7), "mm"))
grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); draw_ht(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); draw_ht(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); draw_ht(); grDevices::dev.off()
