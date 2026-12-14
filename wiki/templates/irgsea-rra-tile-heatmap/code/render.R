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

csv_path <- file.path(data_dir, "irgsea-rra-summary-table.csv")
if (!file.exists(csv_path)) stop("missing irgsea-rra-summary-table.csv")
req <- c("pathway", "cluster", "direction", "status")
df <- rwiki_read_table(csv_path, req, req)
if (anyDuplicated(df[req[1:3]])) stop("(pathway, cluster, direction) must be unique")
df$direction <- tolower(df$direction)
df$status <- tolower(df$status)
if (!all(df$direction %in% c("up", "down"))) stop("direction must be up or down")
if (!all(df$status %in% c("significant", "nonsignificant", "untested"))) stop("status must be significant, nonsignificant, or untested")
if ("rra_pvalue" %in% names(df)) df$rra_pvalue <- rwiki_check_prob(df$rra_pvalue, "rra_pvalue", allow_na = TRUE)
if ("rra_padj" %in% names(df)) df$rra_padj <- rwiki_check_prob(df$rra_padj, "rra_padj", allow_na = TRUE)
if ("n_methods_direction" %in% names(df)) df$n_methods_direction <- rwiki_check_int_order(df$n_methods_direction, "n_methods_direction")
if ("cluster_order" %in% names(df)) df$cluster_order <- rwiki_check_int_order(df$cluster_order, "cluster_order")
if ("pathway_order" %in% names(df)) df$pathway_order <- rwiki_check_int_order(df$pathway_order, "pathway_order")

has_padj <- "rra_padj" %in% names(df) && any(!is.na(df$rra_padj))
has_pval <- "rra_pvalue" %in% names(df) && any(!is.na(df$rra_pvalue))
if (has_padj) {
  p_use <- df$rra_padj
  p_leg_title <- "Adjusted P"
} else if (has_pval) {
  p_use <- df$rra_pvalue
  p_leg_title <- "P Value"
} else {
  stop("significant rows require rra_padj or rra_pvalue")
}
df$p_use <- p_use
if (any(df$status == "significant" & is.na(df$p_use))) stop("significant rows require non-missing values in the selected P-value column")

cluster_order <- unique(df$cluster)
if ("cluster_order" %in% names(df)) {
  co <- tapply(df$cluster_order, df$cluster, min)
  cluster_order <- names(co)[order(co, names(co))]
}
path_order <- unique(df$pathway)
if ("pathway_order" %in% names(df)) {
  po <- tapply(df$pathway_order, df$pathway, min)
  path_order <- names(po)[order(po, names(po))]
}
top_n <- as.integer(num(style$top_n, 25))
if (!is.finite(top_n) || top_n < 1) stop("top_n must be a positive integer")
sig_pw <- unique(df$pathway[df$status == "significant"])
ordered_sig <- intersect(path_order, sig_pw)
ordered_rest <- setdiff(path_order, ordered_sig)
pw_sel <- head(c(ordered_sig, ordered_rest), top_n)
df <- df[df$pathway %in% pw_sel, , drop = FALSE]

dir_ord <- intersect(c("down", "up"), unique(df$direction))
col_meta <- expand.grid(direction = dir_ord, cluster = cluster_order, stringsAsFactors = FALSE)
col_meta <- col_meta[order(match(col_meta$cluster, cluster_order), match(col_meta$direction, c("down", "up"))), ]
col_meta$col_id <- paste(col_meta$cluster, col_meta$direction, sep = "\r")
state_mat <- matrix("untested", nrow = length(pw_sel), ncol = nrow(col_meta), dimnames = list(pw_sel, col_meta$col_id))
p_mat <- matrix(NA_real_, nrow = length(pw_sel), ncol = nrow(col_meta), dimnames = list(pw_sel, col_meta$col_id))
score_mat <- matrix(0, nrow = length(pw_sel), ncol = nrow(col_meta), dimnames = list(pw_sel, col_meta$col_id))
for (k in seq_len(nrow(df))) {
  cid <- paste(df$cluster[k], df$direction[k], sep = "\r")
  if (!cid %in% col_meta$col_id) next
  state <- if (df$status[k] == "significant") paste0("significant_", df$direction[k]) else df$status[k]
  state_mat[df$pathway[k], cid] <- state
  p_mat[df$pathway[k], cid] <- df$p_use[k]
  if (!is.na(df$p_use[k])) score_mat[df$pathway[k], cid] <- ifelse(df$direction[k] == "up", 1, -1) * min(12, -log10(max(df$p_use[k], .Machine$double.xmin)))
}

row_dend <- FALSE
if (nrow(score_mat) >= 3) {
  row_dend <- tryCatch(as.dendrogram(stats::hclust(stats::dist(score_mat), method = "complete")), error = function(e) FALSE)
}
status_cols <- c("significant_up" = "#F87669", "significant_down" = "#5B9BD5", "nonsignificant" = "#D0DFE6", "untested" = "#F2F4F7")
igv_cols <- c(
  "#5050FF", "#CE3D32", "#749B58", "#F0E685", "#466983", "#BA6338",
  "#5DB1DD", "#802268", "#6BD76B", "#D595A7", "#924822", "#837B8D",
  "#C75127", "#D58F5C", "#7A65A5", "#E4AF69", "#3B1B53", "#CDDEB7",
  "#612A79", "#AE1F63", "#E7C76F", "#5A655E", "#CC9900", "#99CC00"
)
n_cl <- length(cluster_order)
cl_pal <- if (n_cl <= length(igv_cols)) igv_cols[seq_len(n_cl)] else c(igv_cols, grDevices::hcl.colors(n_cl - length(igv_cols), palette = "Dark 3"))
cluster_cols <- stats::setNames(cl_pal, cluster_order)
dir_cols <- c("down" = "#4575B4", "up" = "#D73027")
col_meta$cluster <- factor(col_meta$cluster, levels = cluster_order)
col_meta$direction <- factor(col_meta$direction, levels = dir_ord)
top_ha <- ComplexHeatmap::HeatmapAnnotation(
  Cluster = col_meta$cluster,
  Direction = col_meta$direction,
  col = list(Cluster = cluster_cols, Direction = dir_cols),
  annotation_name_side = "right",
  annotation_name_gp = grid::gpar(fontsize = 7.2, fontface = "bold"),
  gap = grid::unit(1, "mm"),
  annotation_legend_param = list(title_gp = grid::gpar(fontsize = 7.5, fontface = "bold"), labels_gp = grid::gpar(fontsize = 6.8)),
  show_legend = FALSE
)

star_for <- function(p) ifelse(is.na(p), "", ifelse(p < 1e-4, "****", ifelse(p < 1e-3, "***", ifelse(p < 1e-2, "**", ifelse(p <= 0.05, "*", "")))))
is_sig_cell <- state_mat %in% c("significant_up", "significant_down")
star_vec <- ifelse(is_sig_cell, star_for(as.vector(p_mat)), "")
star_mat <- matrix(star_vec, nrow = nrow(p_mat), dimnames = dimnames(p_mat))
cell_size <- max(5.8, min(8.0, 8.2 - nrow(state_mat) * 0.035))
row_fs <- max(5.8, min(7.2, 7.5 - max(nchar(pw_sel)) * 0.028))
measure_in <- function(strings, fs) {
  tf <- tempfile(tmpdir = out_dir, fileext = ".pdf")
  grDevices::cairo_pdf(tf, width = 12, height = 4)
  on.exit({ grDevices::dev.off(); unlink(tf) }, add = TRUE)
  grid::pushViewport(grid::viewport(gp = grid::gpar(fontsize = fs)))
  max(grid::convertWidth(grid::stringWidth(strings), "in", valueOnly = TRUE), 0.3)
}
row_name_in <- measure_in(pw_sel, row_fs) + 0.24
leg_text_in <- measure_in(c(cluster_order, "significant (down)", "untested  ×", "**** < 0.0001"), 7.0) + 0.62
ht <- ComplexHeatmap::Heatmap(
  state_mat, name = "RRA Status", col = status_cols, show_heatmap_legend = FALSE,
  cluster_rows = row_dend, cluster_columns = FALSE,
  top_annotation = top_ha, show_column_names = FALSE,
  row_names_side = "right", row_names_gp = grid::gpar(fontsize = row_fs),
  row_names_max_width = grid::unit(row_name_in, "in"),
  rect_gp = grid::gpar(col = "white", lwd = 1.8),
  cell_fun = function(j, i, x, y, width, height, fill) {
    if (state_mat[i, j] == "untested") {
      grid::grid.text("×", x, y, gp = grid::gpar(col = "#7A828E", fontsize = cell_size + 1.5, fontface = "bold"))
    } else if (nzchar(star_mat[i, j])) {
      grid::grid.text(star_mat[i, j], x, y, gp = grid::gpar(col = "black", fontsize = cell_size + 1.2, fontface = "bold"))
    }
  },
  heatmap_legend_param = list(title = "RRA Status", title_gp = grid::gpar(fontsize = 7.5, fontface = "bold"), labels_gp = grid::gpar(fontsize = 6.8), grid_width = grid::unit(0.32, "cm"), grid_height = grid::unit(0.32, "cm"))
)
legend_gp <- grid::gpar(fontsize = 6.8)
title_gp <- grid::gpar(fontsize = 7.5, fontface = "bold")
leg_cluster <- ComplexHeatmap::Legend(title = "Cluster", labels = cluster_order, legend_gp = grid::gpar(fill = cluster_cols), title_gp = title_gp, labels_gp = legend_gp, grid_width = grid::unit(0.32, "cm"), grid_height = grid::unit(0.32, "cm"))
leg_dir <- ComplexHeatmap::Legend(title = "Direction", labels = dir_ord, legend_gp = grid::gpar(fill = dir_cols[dir_ord]), title_gp = title_gp, labels_gp = legend_gp, grid_width = grid::unit(0.32, "cm"), grid_height = grid::unit(0.32, "cm"))
leg_status <- ComplexHeatmap::Legend(title = "RRA Status", labels = c("significant (up)", "significant (down)", "nonsignificant", "untested  ×"), legend_gp = grid::gpar(fill = unname(status_cols)), title_gp = title_gp, labels_gp = legend_gp, grid_width = grid::unit(0.32, "cm"), grid_height = grid::unit(0.32, "cm"))
p_legend <- ComplexHeatmap::Legend(title = p_leg_title, labels = c("≤ 0.05", "< 0.01", "< 0.001", "< 0.0001"), type = "points", pch = c("*", "**", "***", "****"), legend_gp = grid::gpar(col = "black", fontsize = 8), title_gp = title_gp, labels_gp = legend_gp)
legend_list <- list(leg_cluster, leg_dir, leg_status, p_legend)

n_col <- ncol(state_mat); n_row <- nrow(state_mat)
body_w_in <- max(3.6, n_col * 0.25)
if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 5.2) stop("width_in is too small")
} else w_in <- max(7.2, min(18.5, 1.35 + body_w_in + row_name_in + leg_text_in))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 4.0) stop("height_in is too small")
} else h_in <- max(4.8, min(13.0, max(2.0 + n_row * 0.25, 2.8 + n_cl * 0.22)))
dpi_val <- as.integer(num(style$dpi, 300))

draw_ht <- function() ComplexHeatmap::draw(ht, heatmap_legend_side = "right", annotation_legend_side = "right", heatmap_legend_list = legend_list, merge_legend = TRUE, padding = grid::unit(c(4, 6, 5, 6), "mm"))
grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); draw_ht(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); draw_ht(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); draw_ht(); grDevices::dev.off()
