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
txt <- function(x, default = "") if (is.null(x)) default else as.character(x)

csv_path <- file.path(data_dir, "group-feature-matrix.csv")
if (!file.exists(csv_path)) stop("missing group-feature-matrix.csv")
req <- c("group", "feature", "value", "lineage", "feature_group")
df <- rwiki_read_table(csv_path, req, c("group", "feature", "lineage", "feature_group"))
df$value <- rwiki_check_finite_range(df$value, "value")
if (anyDuplicated(df[c("group", "feature")])) stop("(group, feature) must be unique")
feat_levels <- unique(df$feature)
grp_levels <- unique(df$group)
class_by_feature <- tapply(df$feature_group, df$feature, function(x) length(unique(x)))
if (any(class_by_feature != 1L)) stop("feature_group must be constant for each feature")
lineage_by_group <- tapply(df$lineage, df$group, function(x) length(unique(x)))
if (any(lineage_by_group != 1L)) stop("lineage must be constant for each group")

mat <- matrix(NA_real_, nrow = length(feat_levels), ncol = length(grp_levels), dimnames = list(feat_levels, grp_levels))
mat[cbind(match(df$feature, feat_levels), match(df$group, grp_levels))] <- df$value
if (anyNA(mat)) stop("group-feature matrix must be complete: every feature needs a finite value for every group")
class_vec <- vapply(feat_levels, function(x) df$feature_group[match(x, df$feature)], character(1))
lineage_vec <- vapply(grp_levels, function(x) df$lineage[match(x, df$group)], character(1))
class_levels <- unique(class_vec)
lineage_levels <- unique(lineage_vec)
class_vec <- factor(class_vec, levels = class_levels)
lineage_vec <- factor(lineage_vec, levels = lineage_levels)

value_mode <- txt(style$value_mode, "precomputed")
if (!value_mode %in% c("precomputed", "row_zscore")) stop("value_mode must be precomputed or row_zscore")
plot_mat <- mat
if (value_mode == "row_zscore") {
  for (i in seq_len(nrow(plot_mat))) {
    m <- mean(plot_mat[i, ]); s <- stats::sd(plot_mat[i, ])
    plot_mat[i, ] <- if (is.finite(s) && s > 0) (plot_mat[i, ] - m) / s else rep(0, ncol(plot_mat))
  }
}

parse_highlights <- function(hf, valid_names) {
  if (is.null(hf) || !length(hf)) return(character())
  if (is.list(hf) || length(hf) > 1L) {
    out <- trimws(as.character(unlist(hf, use.names = FALSE)))
    return(unique(out[nzchar(out)]))
  }
  s <- trimws(as.character(hf[1]))
  if (!nzchar(s)) return(character())
  if (s %in% valid_names) return(s)
  if (grepl("[|;]", s)) {
    out <- trimws(unlist(strsplit(s, "[|;]")))
    return(unique(out[nzchar(out)]))
  }
  s
}
highlight <- parse_highlights(style$highlight_features, rownames(plot_mat))
missing_hi <- setdiff(highlight, rownames(plot_mat))
if (length(missing_hi)) stop(paste("highlight_features not present:", paste(missing_hi, collapse = "; ")))
row_var <- apply(mat, 1, stats::var)
labels_per_class <- as.integer(num(style$labels_per_class, 2))
if (!is.finite(labels_per_class) || labels_per_class < 1) stop("labels_per_class must be positive")
if (length(highlight)) {
  selected <- highlight
} else if (nrow(plot_mat) <= labels_per_class * length(class_levels)) {
  selected <- rownames(plot_mat)
} else {
  selected <- unlist(lapply(class_levels, function(cl) {
    ix <- which(as.character(class_vec) == cl)
    ix <- ix[order(-row_var[ix], rownames(plot_mat)[ix])]
    rownames(plot_mat)[ix[seq_len(min(length(ix), labels_per_class))]]
  }), use.names = FALSE)
}
sel <- match(selected, rownames(plot_mat))
sel <- sel[!is.na(sel)]
label_width <- as.integer(num(style$label_width, 38))
trunc_one <- function(x, n) ifelse(nchar(x) > n, paste0(substr(x, 1, max(1, n - 1)), "…"), x)
sel_labels <- trunc_one(rownames(plot_mat)[sel], label_width)

wrap_token <- function(s, width) {
  s <- trimws(as.character(s))
  if (!nzchar(s)) return("")
  toks <- unlist(strsplit(gsub("([_/-])", "\\1 ", s), "\\s+"))
  toks <- toks[nzchar(toks)]
  lines <- character(); cur <- ""
  for (tk in toks) {
    if (nchar(tk) > width) {
      if (nzchar(cur)) { lines <- c(lines, cur); cur <- "" }
      idx <- seq(1L, nchar(tk), by = width)
      chunks <- substring(tk, idx, pmin(idx + width - 1L, nchar(tk)))
      if (length(chunks) > 1L) lines <- c(lines, chunks[-length(chunks)])
      cur <- chunks[length(chunks)]
    } else if (!nzchar(cur)) {
      cur <- tk
    } else {
      sep <- if (grepl("[_/-]$", cur)) "" else " "
      if (nchar(cur) + nchar(sep) + nchar(tk) <= width) cur <- paste0(cur, sep, tk)
      else { lines <- c(lines, cur); cur <- tk }
    }
  }
  paste(c(lines, cur), collapse = "\n")
}
measure_in <- function(strings, fs) {
  tf <- tempfile(tmpdir = out_dir, fileext = ".pdf")
  grDevices::cairo_pdf(tf, width = 12, height = 4)
  on.exit({ grDevices::dev.off(); unlink(tf) }, add = TRUE)
  grid::pushViewport(grid::viewport(gp = grid::gpar(fontsize = fs)))
  max(grid::convertWidth(grid::stringWidth(strings), "in", valueOnly = TRUE), 0.3)
}

set3 <- RColorBrewer::brewer.pal(12, "Set3")
class_pal <- if (length(class_levels) <= 12) stats::setNames(set3[seq_along(class_levels)], class_levels) else stats::setNames(scales::hue_pal()(length(class_levels)), class_levels)
extra_cols <- c("#0073C2", "#EFC000", "#00A087", "#8E44AD", "#E69F00", "#4DBBD5", "#7E6148", "#8491B4")
group_pal <- stats::setNames(rep(extra_cols, length.out = length(lineage_levels)), lineage_levels)
z_col <- circlize::colorRamp2(c(-2, 0, 2), c("#0073C2", "#FFFFFF", "#EFC000"))

top_ha <- ComplexHeatmap::HeatmapAnnotation(
  Group = lineage_vec,
  col = list(Group = group_pal), show_legend = FALSE,
  annotation_name_side = "left", annotation_name_gp = grid::gpar(fontsize = 7.4, fontface = "bold"), simple_anno_size = grid::unit(0.38, "cm")
)
left_bar <- ComplexHeatmap::rowAnnotation(
  `Metabolite Class` = class_vec,
  col = list(`Metabolite Class` = class_pal), show_legend = FALSE, show_annotation_name = FALSE,
  gp = grid::gpar(col = NA), width = grid::unit(0.32, "cm")
)
mark_width_in <- max(0.95, min(2.65, measure_in(sel_labels, 6.7) + 0.55))
right_ha <- ComplexHeatmap::rowAnnotation(
  mark = ComplexHeatmap::anno_mark(at = sel, labels = sel_labels, labels_gp = grid::gpar(fontsize = 6.7), link_gp = grid::gpar(lwd = 0.65, col = "grey45"), padding = grid::unit(0.7, "mm")),
  width = grid::unit(mark_width_in, "in"), show_annotation_name = FALSE
)

class_leg_labels <- vapply(class_levels, wrap_token, character(1), width = 26)
group_leg_labels <- vapply(lineage_levels, wrap_token, character(1), width = 26)
class_leg <- ComplexHeatmap::Legend(labels = class_leg_labels, title = "Metabolite Class", legend_gp = grid::gpar(fill = unname(class_pal[class_levels])), ncol = 1, title_gp = grid::gpar(fontsize = 7.6, fontface = "bold"), labels_gp = grid::gpar(fontsize = 6.8), grid_height = grid::unit(3.5, "mm"), grid_width = grid::unit(3.5, "mm"), gap = grid::unit(1.8, "mm"))
group_leg <- ComplexHeatmap::Legend(labels = group_leg_labels, title = "Group", legend_gp = grid::gpar(fill = unname(group_pal[lineage_levels])), ncol = 1, title_gp = grid::gpar(fontsize = 7.6, fontface = "bold"), labels_gp = grid::gpar(fontsize = 6.8), grid_height = grid::unit(3.5, "mm"), grid_width = grid::unit(3.5, "mm"), gap = grid::unit(1.8, "mm"))
z_leg <- ComplexHeatmap::Legend(col_fun = z_col, title = "Z-score", direction = "vertical", at = c(-2, -1, 0, 1, 2), labels = c("−2", "−1", "0", "1", "2"), legend_height = grid::unit(3.0, "cm"), title_position = "topleft", title_gp = grid::gpar(fontsize = 7.6, fontface = "bold"), labels_gp = grid::gpar(fontsize = 6.8), grid_width = grid::unit(0.32, "cm"))

ht_main <- ComplexHeatmap::Heatmap(
  plot_mat, name = "Z-score internal", col = z_col,
  row_split = class_vec, cluster_rows = TRUE, cluster_row_slices = TRUE,
  cluster_columns = TRUE, row_gap = grid::unit(1.2, "mm"),
  show_row_names = FALSE, show_column_names = FALSE, row_title = NULL, column_title = NULL,
  top_annotation = top_ha, right_annotation = right_ha,
  border = FALSE, rect_gp = grid::gpar(col = NA), show_heatmap_legend = FALSE
)
ht_all <- left_bar + ht_main

n_row <- nrow(plot_mat); n_col <- ncol(plot_mat); n_class <- length(class_levels)
leg_lines <- unlist(strsplit(c(class_leg_labels, group_leg_labels, "Metabolite Class"), "\n", fixed = TRUE))
leg_w_in <- measure_in(leg_lines, 7.2) + 0.65
body_w_in <- max(4.2, min(6.6, 3.8 + n_col * 0.015))
if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 6.5) stop("width_in is too small")
} else w_in <- max(8.8, min(16.0, 0.95 + body_w_in + mark_width_in + leg_w_in))
n_leg_rows <- sum(lengths(strsplit(class_leg_labels, "\n", fixed = TRUE))) + sum(lengths(strsplit(group_leg_labels, "\n", fixed = TRUE)))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 5.2) stop("height_in is too small")
} else h_in <- max(6.2, min(13.0, max(2.5 + n_row * 0.15 + n_class * 0.11, 2.8 + n_leg_rows * 0.19)))
dpi_val <- as.integer(num(style$dpi, 300))

draw_ht <- function() {
  ComplexHeatmap::draw(ht_all,
    main_heatmap = "Z-score internal",
    heatmap_legend_side = "right", annotation_legend_side = "right",
    heatmap_legend_list = list(class_leg, group_leg, z_leg),
    padding = grid::unit(c(4, 5, 4, 5), "mm"))
}
grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); draw_ht(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); draw_ht(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); draw_ht(); grDevices::dev.off()
