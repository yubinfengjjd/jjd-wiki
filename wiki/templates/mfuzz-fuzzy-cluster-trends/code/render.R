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

trend_path <- file.path(data_dir, "fuzzy-cluster-trend-table.csv")
if (!file.exists(trend_path)) stop("missing fuzzy-cluster-trend-table.csv")
req <- c("feature", "cluster", "timepoint", "time_order", "value", "membership")
df <- rwiki_read_table(trend_path, req, c("feature", "cluster", "timepoint"))
df$time_order <- rwiki_check_int_order(df$time_order, "time_order")
df$value <- rwiki_check_finite_range(df$value, "value")
df$membership <- rwiki_check_prob(df$membership, "membership")
if (anyDuplicated(df[c("feature", "timepoint")])) stop("(feature, timepoint) must be unique")
tp_map <- unique(df[c("time_order", "timepoint")])
if (anyDuplicated(tp_map$time_order) || anyDuplicated(tp_map$timepoint)) stop("time_order and timepoint must map one-to-one")
tp_map <- tp_map[order(tp_map$time_order), ]
feature_n <- table(df$feature)
if (any(feature_n != nrow(tp_map))) stop("every feature must have exactly one value at every timepoint")
cluster_order <- unique(df$cluster)
num_cluster <- suppressWarnings(as.numeric(cluster_order))
if (!any(is.na(num_cluster))) cluster_order <- cluster_order[order(num_cluster)]
df$cluster <- factor(df$cluster, levels = cluster_order)
df$time_order <- as.integer(df$time_order)
feat_mem <- tapply(df$membership, df$feature, mean)
feat_ord <- names(feat_mem)[order(feat_mem, names(feat_mem))]
df$feature <- factor(df$feature, levels = feat_ord)
df <- df[order(df$cluster, df$feature, df$time_order), ]

center_path <- file.path(data_dir, "fuzzy-cluster-centers-table.csv")
has_center <- file.exists(center_path)
if (has_center) {
  cen_req <- c("cluster", "timepoint", "time_order", "center_value")
  centers <- rwiki_read_table(center_path, cen_req, c("cluster", "timepoint"))
  centers$time_order <- rwiki_check_int_order(centers$time_order, "center time_order")
  centers$center_value <- rwiki_check_finite_range(centers$center_value, "center_value")
  if ("cluster_size" %in% names(centers)) {
    centers$cluster_size <- rwiki_check_int_order(centers$cluster_size, "cluster_size")
    size_bad <- tapply(centers$cluster_size, centers$cluster, function(x) length(unique(x)))
    if (any(size_bad != 1L)) stop("cluster_size must be constant within each cluster")
    if (any(centers$cluster_size < 1)) stop("cluster_size must be positive")
  }
  if (anyDuplicated(centers[c("cluster", "timepoint")])) stop("(cluster, timepoint) must be unique in center table")
  if (!all(centers$cluster %in% cluster_order)) stop("center table contains clusters absent from trend table")
  center_keys <- paste(centers$cluster, centers$timepoint, sep = "\r")
  trend_keys <- paste(df$cluster, df$timepoint, sep = "\r")
  if (!all(center_keys %in% trend_keys)) stop("center table timepoints do not match trend table")
  expected_ord <- tp_map$time_order[match(centers$timepoint, tp_map$timepoint)]
  if (any(is.na(expected_ord)) || any(centers$time_order != expected_ord)) {
    stop("center table time_order conflicts with trend table timepoint order")
  }
  center_n <- table(centers$cluster)
  if (!all(cluster_order %in% names(center_n)) || any(center_n[cluster_order] != nrow(tp_map))) stop("center table must provide a complete curve for every cluster")
  centers$cluster <- factor(centers$cluster, levels = cluster_order)
  centers <- centers[order(centers$cluster, centers$time_order), ]
  shown_map <- tapply(as.character(df$feature), df$cluster, function(x) length(unique(x)))
  size_map <- if ("cluster_size" %in% names(centers)) tapply(centers$cluster_size, centers$cluster, max) else shown_map
  center_label <- "Cluster center"
} else {
  centers <- aggregate(value ~ cluster + timepoint + time_order, data = df, FUN = mean)
  names(centers)[names(centers) == "value"] <- "center_value"
  centers$cluster <- factor(centers$cluster, levels = cluster_order)
  centers <- centers[order(centers$cluster, centers$time_order), ]
  shown_map <- tapply(as.character(df$feature), df$cluster, function(x) length(unique(x)))
  size_map <- shown_map
  center_label <- "Input mean"
}
wrap_token <- function(s, width = 26) {
  toks <- unlist(strsplit(gsub("([_/-])", "\\1 ", s), "\\s+"))
  toks <- toks[nzchar(toks)]
  lines <- character(); cur <- ""
  for (tk in toks) {
    sep <- if (nzchar(cur) && !grepl("[_/-]$", cur)) " " else ""
    if (!nzchar(cur)) {
      cur <- tk
    } else if (nchar(cur) + nchar(sep) + nchar(tk) <= width) {
      cur <- paste0(cur, sep, tk)
    } else {
      lines <- c(lines, cur); cur <- tk
    }
    while (nchar(cur) > width) {
      lines <- c(lines, substr(cur, 1, width)); cur <- substr(cur, width + 1, nchar(cur))
    }
  }
  if (nzchar(cur)) lines <- c(lines, cur)
  paste(lines, collapse = "\n")
}
cl_labels <- stats::setNames(vapply(cluster_order, function(cl) {
  sh <- as.integer(shown_map[[cl]])
  tot <- as.integer(size_map[[cl]])
  base_nm <- if (grepl("^cluster\\b", cl, ignore.case = TRUE) || nchar(cl) > 6L) cl else paste0("Cluster ", cl)
  cnt_str <- if (tot > sh) sprintf("(%d/%d)", sh, tot) else sprintf("(n = %d)", tot)
  wrapped_nm <- wrap_token(base_nm, width = 28)
  nm_lines <- strsplit(wrapped_nm, "\n", fixed = TRUE)[[1]]
  last_ln <- nm_lines[length(nm_lines)]
  if (nchar(last_ln) + 1L + nchar(cnt_str) <= 28L) {
    nm_lines[length(nm_lines)] <- paste(last_ln, cnt_str)
  } else {
    nm_lines <- c(nm_lines, cnt_str)
  }
  paste(nm_lines, collapse = "\n")
}, character(1)), cluster_order)
df$panel <- cl_labels[as.character(df$cluster)]
centers$panel <- cl_labels[as.character(centers$cluster)]
panel_levels <- unname(cl_labels)
df$panel <- factor(df$panel, levels = panel_levels)
centers$panel <- factor(centers$panel, levels = panel_levels)

nc <- length(cluster_order)
ncol_grid <- as.integer(num(style$ncol, ceiling(sqrt(nc))))
if (!is.finite(ncol_grid) || ncol_grid < 1) stop("ncol must be a positive integer")
x_breaks <- tp_map$time_order
x_labels <- as.character(tp_map$timepoint)
target_ticks <- 9
max_x_chars <- max(nchar(x_labels), 1)
if (max_x_chars > 8) target_ticks <- max(4, floor(50 / max_x_chars))
if (length(x_breaks) > target_ticks) {
  keep <- unique(round(seq(1, length(x_breaks), length.out = target_ticks)))
  x_breaks <- x_breaks[keep]; x_labels <- x_labels[keep]
}
numlab <- function(x) gsub("-", "−", scales::number(x))
mem_cols <- c("#2C7BB6", "#74ADD1", "#FDAE61", "#D7191C")
line_size <- num(style$center_linewidth, 1.25)
point_size <- num(style$center_point_size, ifelse(nrow(tp_map) > 12, 1.6, 2.2))

p <- ggplot2::ggplot() +
  ggplot2::geom_hline(yintercept = 0, color = "gray70", linewidth = 0.45) +
  ggplot2::geom_line(data = df, ggplot2::aes(x = time_order, y = value, group = feature, color = membership, alpha = membership), linewidth = 0.42) +
  ggplot2::geom_line(data = centers, ggplot2::aes(x = time_order, y = center_value, group = cluster, linetype = center_label), color = "#2C3E50", linewidth = line_size) +
  ggplot2::geom_point(data = centers, ggplot2::aes(x = time_order, y = center_value, group = cluster), color = "#2C3E50", shape = 19, size = point_size) +
  ggplot2::facet_wrap(~ panel, ncol = ncol_grid, scales = if (isTRUE(style$free_y)) "free_y" else "fixed") +
  ggplot2::scale_linetype_manual(values = stats::setNames("solid", center_label), name = NULL, guide = ggplot2::guide_legend(order = 2, override.aes = list(color = "#2C3E50", linewidth = line_size, alpha = 1))) +
  ggplot2::scale_color_gradientn(colors = mem_cols, limits = c(0, 1), name = "Membership", guide = ggplot2::guide_colorbar(order = 1)) +
  ggplot2::scale_alpha_continuous(range = c(0.22, 0.85), guide = "none") +
  ggplot2::scale_x_continuous(breaks = x_breaks, labels = x_labels) +
  ggplot2::scale_y_continuous(labels = numlab) +
  ggplot2::labs(title = if (nzchar(txt(style$title, ""))) txt(style$title, "") else NULL, x = txt(style$x_lab, "Time / state"), y = txt(style$y_lab, "Standardized expression"), color = "Membership") +
  ggplot2::theme_bw(base_size = 9) +
  ggplot2::theme(
    panel.background = ggplot2::element_rect(fill = "#F8F9FA", color = NA),
    plot.background = ggplot2::element_rect(fill = "white", color = NA),
    panel.grid.major.y = ggplot2::element_line(color = "gray90", linewidth = 0.35),
    panel.grid.major.x = ggplot2::element_line(color = "gray92", linewidth = 0.25),
    panel.grid.minor = ggplot2::element_blank(),
    panel.border = ggplot2::element_rect(color = "gray70", fill = NA, linewidth = 0.8),
    strip.background = ggplot2::element_rect(fill = "white", color = "gray70"),
    strip.text = ggplot2::element_text(face = "bold", color = "#333333", size = 8.5),
    axis.title = ggplot2::element_text(face = "bold", color = "#333333"),
    axis.text = ggplot2::element_text(color = "#333333"),
    legend.position = "right",
    legend.title = ggplot2::element_text(face = "bold"),
    plot.title = ggplot2::element_text(face = "bold", hjust = 0.5, color = "#333333"),
    plot.subtitle = ggplot2::element_text(hjust = 0.5, color = "grey35")
  )
x_angle <- ifelse(max_x_chars > 8, 90, ifelse(length(tp_map$time_order) > 8, 45, 0))
x_hjust <- ifelse(x_angle > 0, 1, 0.5)
x_vjust <- ifelse(x_angle == 45, 1, 0.5)
if (x_angle > 0) {
  p <- p + ggplot2::theme(axis.text.x = ggplot2::element_text(angle = x_angle, hjust = x_hjust, vjust = x_vjust, size = 6.8))
}

strip_lines <- max(vapply(strsplit(panel_levels, "\n", fixed = TRUE), length, integer(1)))
max_strip_chars <- max(vapply(strsplit(panel_levels, "\n", fixed = TRUE), function(z) max(nchar(z)), numeric(1)))
panel_w_in <- max(2.25 + nrow(tp_map) * 0.018, max_strip_chars * 0.088 + 0.45)
bottom_extra_in <- if (x_angle == 90) min(2.2, max(0.7, max_x_chars * 0.055)) else if (x_angle == 45) 0.55 else 0.15
nrow_grid <- ceiling(nc / ncol_grid)
if (!is.null(style$width_in)) {
  w_in <- as.numeric(style$width_in); if (!is.finite(w_in) || w_in < 5.2) stop("width_in is too small")
} else w_in <- max(6.8, min(16.0, 2.3 + ncol_grid * panel_w_in))
if (!is.null(style$height_in)) {
  h_in <- as.numeric(style$height_in); if (!is.finite(h_in) || h_in < 4.2) stop("height_in is too small")
} else h_in <- max(4.8, min(13.5, 1.35 + nrow_grid * (2.25 + (strip_lines - 1) * 0.24) + bottom_extra_in))
dpi_val <- as.integer(num(style$dpi, 300))

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); print(p); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); print(p); grDevices::dev.off()
