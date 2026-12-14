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

csv_path <- file.path(data_dir, "ordination-scatter-table.csv")
if (!file.exists(csv_path)) stop("missing ordination-scatter-table.csv")
req <- c("entity_id", "dim1", "dim2", "group")
df <- rwiki_read_table(csv_path, req, req)
df$dim1 <- rwiki_check_finite_range(df$dim1, "dim1")
df$dim2 <- rwiki_check_finite_range(df$dim2, "dim2")
if (anyDuplicated(df$entity_id)) stop("entity_id must be unique")
if (length(unique(df$group)) < 2L) stop("at least two groups are required")
df$group <- factor(df$group, levels = unique(df$group))
group_levels <- levels(df$group)

unique_nonmissing <- function(x) unique(x[!is.na(x) & nzchar(trimws(as.character(x)))])
ve1 <- if ("var_exp_1" %in% names(df)) unique_nonmissing(df$var_exp_1) else character()
ve2 <- if ("var_exp_2" %in% names(df)) unique_nonmissing(df$var_exp_2) else character()
if (length(ve1) > 1L || length(ve2) > 1L) stop("var_exp values must be constant within one panel")
fmt_ve <- function(x) {
  v <- suppressWarnings(as.numeric(x))
  if (!length(v) || !is.finite(v)) NULL else paste0(" (", format(v, digits = 3, nsmall = 1), "%)")
}
x_lab <- txt(style$x_lab, paste0("T score [1]", if (length(ve1)) fmt_ve(ve1[1]) else ""))
y_lab <- txt(style$y_lab, paste0("Orthogonal T score [1]", if (length(ve2)) fmt_ve(ve2[1]) else ""))
stat_txt <- NULL
if ("stat_label" %in% names(df)) {
  st <- unique_nonmissing(df$stat_label)
  if (length(st) > 1L) stop("stat_label must be constant within one panel")
  if (length(st) == 1L) stat_txt <- as.character(st[1])
}

ellipse_level <- num(style$ellipse_level, 0.95)
if (!is.finite(ellipse_level) || ellipse_level <= 0 || ellipse_level >= 1) stop("ellipse_level must be in (0, 1)")
valid_list <- list()
for (g in group_levels) {
  sub <- df[df$group == g, , drop = FALSE]
  ok <- nrow(sub) >= 4L && stats::sd(sub$dim1) > 0 && stats::sd(sub$dim2) > 0
  if (ok) {
    cc <- stats::cov(cbind(sub$dim1, sub$dim2))
    ok <- is.finite(det(cc)) && abs(det(cc)) > .Machine$double.eps
  }
  if (ok) valid_list[[g]] <- sub
}
ellipse_df <- if (length(valid_list)) do.call(rbind, valid_list) else df[0, , drop = FALSE]

base_cols <- c(
  "#E6184B", "#3BB34B", "#0073C2", "#E69F00", "#8E44AD", "#00A087",
  "#D55E00", "#CC79A7", "#3C5488", "#7E6148", "#1B9E77", "#666666"
)
base_shapes <- c(2, 3, 0, 4, 5, 1, 6, 8, 7, 9, 10, 12)
n_grp <- length(group_levels)
col_vec <- if (n_grp <= length(base_cols)) base_cols[seq_len(n_grp)] else c(base_cols, grDevices::hcl.colors(n_grp - length(base_cols), palette = "Dark 3"))
shp_vec <- rep(base_shapes, length.out = n_grp)
grp_cols <- stats::setNames(col_vec, group_levels)
grp_shapes <- stats::setNames(shp_vec, group_levels)
show_labels <- txt(style$show_sample_labels, "auto")
if (!show_labels %in% c("auto", "true", "false")) stop("show_sample_labels must be auto, true, or false")
label_on <- show_labels == "true" || (show_labels == "auto" && nrow(df) <= 20)
legend_mode <- txt(style$legend_position, "auto")
max_group_chars <- max(nchar(group_levels))
exp_mult <- if (label_on) 0.14 else 0.08

xr <- range(df$dim1); yr <- range(df$dim2)
xspan <- if (diff(xr) > 0) diff(xr) else 1
yspan <- if (diff(yr) > 0) diff(yr) else 1
px_lo <- xr[1] - xspan * exp_mult; px_hi <- xr[2] + xspan * exp_mult
py_lo <- yr[1] - yspan * exp_mult; py_hi <- yr[2] + yspan * exp_mult
nx <- (df$dim1 - px_lo) / (px_hi - px_lo)
ny <- (df$dim2 - py_lo) / (py_hi - py_lo)
corner_spec <- list(
  TR = list(pos = c(0.985, 0.985), just = c(1, 1), right = TRUE, top = TRUE),
  BR = list(pos = c(0.985, 0.015), just = c(1, 0), right = TRUE, top = FALSE),
  BL = list(pos = c(0.015, 0.015), just = c(0, 0), right = FALSE, top = FALSE),
  TL = list(pos = c(0.015, 0.985), just = c(0, 1), right = FALSE, top = TRUE)
)
corner_hits <- function(ck, bw, bh, pad) {
  cs <- corner_spec[[ck]]
  xin <- if (cs$right) nx >= (1 - bw - 0.015 - pad) else nx <= (bw + 0.015 + pad)
  yin <- if (cs$top) ny >= (1 - bh - 0.015 - pad) else ny <= (bh + 0.015 + pad)
  sum(xin & yin)
}

stat_corner <- NULL
if (!is.null(stat_txt)) {
  st_lines <- strsplit(stat_txt, "\n", fixed = TRUE)[[1]]
  st_w <- min(0.40, max(0.20, 0.05 + max(nchar(st_lines)) * 0.013))
  st_h <- min(0.32, 0.05 + length(st_lines) * 0.048)
  st_ord <- c("TL", "BL", "BR", "TR")
  st_counts <- vapply(st_ord, corner_hits, integer(1), bw = st_w, bh = st_h, pad = 0.025)
  stat_corner <- st_ord[which.min(st_counts)]
}

leg_w <- min(0.42, max(0.18, 0.08 + max_group_chars * 0.015))
leg_h <- min(0.36, 0.06 + n_grp * 0.068)
leg_pad <- if (label_on) 0.09 else 0.03
leg_cands <- setdiff(c("TR", "BR", "BL", "TL"), if (is.null(stat_corner)) character() else stat_corner)
leg_counts <- vapply(leg_cands, corner_hits, integer(1), bw = leg_w, bh = leg_h, pad = leg_pad)
legend_corner <- NULL
if (legend_mode == "inside") {
  legend_corner <- leg_cands[which.min(leg_counts)]
} else if (legend_mode == "auto" && n_grp <= 3L && max_group_chars <= 18) {
  clear_ix <- which(leg_counts == 0L)
  if (length(clear_ix)) legend_corner <- leg_cands[clear_ix[1]]
}
legend_inside <- !is.null(legend_corner)
numlab <- function(x) gsub("-", "−", scales::number(x))

p <- ggplot2::ggplot(df, ggplot2::aes(x = dim1, y = dim2, color = group, shape = group)) +
  ggplot2::geom_point(size = 2.8, stroke = 1.05) +
  ggplot2::scale_color_manual(values = grp_cols, name = NULL) +
  ggplot2::scale_shape_manual(values = grp_shapes, name = NULL) +
  ggplot2::scale_x_continuous(labels = numlab, expand = ggplot2::expansion(mult = exp_mult)) +
  ggplot2::scale_y_continuous(labels = numlab, expand = ggplot2::expansion(mult = exp_mult)) +
  ggplot2::labs(title = txt(style$title, "Scores Plot"), x = x_lab, y = y_lab) +
  ggplot2::theme_bw(base_size = 10) +
  ggplot2::theme(
    panel.background = ggplot2::element_rect(fill = "white", color = NA),
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.8),
    panel.grid.major = ggplot2::element_line(color = "#CCCCCC", linetype = "dotted", linewidth = 0.5),
    panel.grid.minor = ggplot2::element_blank(),
    axis.text = ggplot2::element_text(color = "black"),
    axis.title = ggplot2::element_text(face = "bold"),
    plot.title = ggplot2::element_text(face = "bold", hjust = 0.5),
    legend.title = ggplot2::element_blank(),
    legend.key = ggplot2::element_rect(fill = "white", color = NA)
  )
if (nrow(ellipse_df)) {
  p <- p + ggplot2::stat_ellipse(data = ellipse_df, ggplot2::aes(x = dim1, y = dim2, fill = group), geom = "polygon", level = ellipse_level, alpha = 0.18, color = NA, show.legend = FALSE) +
    ggplot2::scale_fill_manual(values = grp_cols, guide = "none")
}
if (label_on) {
  p <- p + ggrepel::geom_text_repel(ggplot2::aes(label = entity_id), size = 2.35, color = "black", segment.color = "grey55", segment.size = 0.25, box.padding = 0.42, point.padding = 0.30, force = 2.5, max.overlaps = Inf, seed = 42, show.legend = FALSE)
}
if (legend_inside) {
  lc <- corner_spec[[legend_corner]]
  p <- p + ggplot2::theme(legend.position = lc$pos, legend.justification = lc$just, legend.background = ggplot2::element_rect(fill = "white", color = "black", linewidth = 0.5), legend.margin = ggplot2::margin(4, 6, 4, 6))
} else {
  p <- p + ggplot2::theme(legend.position = "right", legend.background = ggplot2::element_rect(fill = "white", color = "black", linewidth = 0.5))
}
if (!is.null(stat_txt)) {
  sc <- corner_spec[[stat_corner]]
  x_card <- if (sc$right) px_hi - (px_hi - px_lo) * 0.025 else px_lo + (px_hi - px_lo) * 0.025
  y_card <- if (sc$top) py_hi - (py_hi - py_lo) * 0.025 else py_lo + (py_hi - py_lo) * 0.025
  p <- p + ggplot2::annotate("label", x = x_card, y = y_card, label = stat_txt, hjust = sc$just[1], vjust = sc$just[2],
    size = 2.75, color = "black", fill = "white", linewidth = 0.45, label.padding = ggplot2::margin(4, 6, 4, 6), lineheight = 0.95)
}

if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 4.8) stop("width_in is too small")
} else w_in <- max(6.2, min(9.2, 6.2 + ifelse(legend_inside, 0, 1.0 + max_group_chars * 0.055)))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 4.8) stop("height_in is too small")
} else h_in <- 6.2
dpi_val <- as.integer(num(style$dpi, 300))

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); print(p); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
