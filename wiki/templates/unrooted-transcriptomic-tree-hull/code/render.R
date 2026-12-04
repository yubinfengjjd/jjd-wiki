#!/usr/bin/env Rscript
# ==============================================================================
# Template: unrooted-transcriptomic-tree-hull (Iron Law 7 Gold · Pure Canvas)
# Interface: group-feature-matrix (group, feature, value; optional lineage)
# Native ape::as.phylo(hclust) + ggtree::ggtree(layout='equal_angle') + clade halos
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(ape)
  library(ggtree)
  library(ggrepel)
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

groups   <- unique(df$group)
features <- unique(df$feature)
if (length(groups) < 3L) stop("Unrooted similarity tree requires at least 3 distinct groups, got: ", length(groups))
if (length(features) < 2L) stop("Unrooted similarity tree requires at least 2 distinct features, got: ", length(features))

mat <- matrix(0.0, nrow = length(groups), ncol = length(features), dimnames = list(groups, features))
for (i in seq_len(nrow(df))) {
  mat[df$group[i], df$feature[i]] <- df$value[i]
}

dist_m <- if (!is.null(style$dist_method)) as.character(style$dist_method) else "euclidean"
hc_m   <- if (!is.null(style$hclust_method)) as.character(style$hclust_method) else "ward.D2"
d_obj  <- if (identical(dist_m, "correlation")) {
  cm <- stats::cor(t(mat), use = "pairwise.complete.obs")
  cm[!is.finite(cm)] <- 0
  stats::as.dist(1 - cm)
} else {
  stats::dist(mat, method = dist_m)
}
hc  <- stats::hclust(d_obj, method = hc_m)
phy <- ape::as.phylo(hc)

k_clades <- if (!is.null(style$n_clades)) as.integer(style$n_clades) else 3L
k_clades <- max(1L, min(k_clades, length(groups) - 1L))
clade_cuts <- stats::cutree(hc, k = k_clades)

has_lin <- "lineage" %in% colnames(df) && any(!is.na(df$lineage) & nzchar(as.character(df$lineage)))
if (has_lin) {
  lin_df <- df[!duplicated(df$group), c("group", "lineage"), drop = FALSE]
  lin_map <- setNames(as.character(lin_df$lineage), lin_df$group)
  lin_map[is.na(lin_map) | !nzchar(lin_map)] <- "Other"
} else {
  lin_map <- setNames(paste0("Clade ", clade_cuts), names(clade_cuts))
}

p_base <- ggtree::ggtree(phy, layout = "equal_angle", colour = "#6E7B8B", linewidth = 0.85)
td <- p_base$data
tips <- td[td$isTip, , drop = FALSE]
tips$lineage <- unname(lin_map[tips$label])
tips$clade   <- as.character(clade_cuts[tips$label])

# Soft circular/oval halo polygons around each clade (works cleanly even for 1-node clades!)
span_xy <- max(diff(range(td$x)), diff(range(td$y)), 1e-3)
pad_r <- span_xy * 0.14
hull_polys <- do.call(rbind, lapply(unique(tips$clade), function(cid) {
  sub <- tips[tips$clade == cid, , drop = FALSE]
  cx <- mean(sub$x); cy <- mean(sub$y)
  rx <- max(abs(sub$x - cx), 0) + pad_r
  ry <- max(abs(sub$y - cy), 0) + pad_r
  th <- seq(0, 2 * pi, length.out = 90)
  data.frame(clade = cid, x = cx + rx * cos(th), y = cy + ry * sin(th), stringsAsFactors = FALSE)
}))

font_fam <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
cpal_raw <- unlist(style$clade_palette)
if (length(cpal_raw) < k_clades) cpal_raw <- grDevices::colorRampPalette(c("#C5B4D8", "#95CE98", "#F3C79E", "#A4CBE4"))(k_clades)
clade_cols <- setNames(cpal_raw[seq_len(k_clades)], as.character(seq_len(k_clades)))

lins <- unique(tips$lineage)
lpal_raw <- unlist(style$lineage_palette)
if (length(lpal_raw) < length(lins)) lpal_raw <- grDevices::colorRampPalette(c("#6A8E5F", "#9FA0CE", "#E69A9A", "#D97C42"))(length(lins))
tip_cols <- setNames(lpal_raw[seq_along(lins)], lins)

br_col <- if (!is.null(style$branch_color)) as.character(style$branch_color) else "#5F7896"
h_alp  <- if (!is.null(style$hull_alpha)) as.numeric(style$hull_alpha) else 0.28
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

xr <- range(c(td$x, hull_polys$x)); yr <- range(c(td$y, hull_polys$y))
mx <- max(diff(xr), 1e-3) * 0.34; my <- max(diff(yr), 1e-3) * 0.26
max_ch <- max(nchar(tips$label))
lbl_sz <- max(2.2, min(3.0, 3.0 - max(0, max_ch - 14) * 0.04))

edges <- td[!is.na(td$parent) & td$node != td$parent, , drop = FALSE]
edges$xend <- td$x[match(edges$parent, td$node)]
edges$yend <- td$y[match(edges$parent, td$node)]

p <- ggplot2::ggplot() +
  ggplot2::geom_polygon(data = hull_polys, ggplot2::aes(x = x, y = y, group = clade, fill = clade), alpha = h_alp, colour = NA) +
  ggplot2::geom_segment(data = edges, ggplot2::aes(x = x, y = y, xend = xend, yend = yend), colour = br_col, linewidth = 0.85) +
  ggplot2::geom_point(data = tips, ggplot2::aes(x = x, y = y, colour = lineage), size = 3.1) +
  ggrepel::geom_text_repel(
    data = tips, ggplot2::aes(x = x, y = y, label = label),
    family = font_fam, fontface = "bold", size = lbl_sz, colour = "#111111",
    box.padding = 0.30, point.padding = 0.22, force = 3.0,
    segment.colour = "#666666", segment.size = 0.30, min.segment.length = 0.15,
    max.overlaps = 50, seed = 42
  ) +
  ggplot2::scale_fill_manual(values = clade_cols, guide = "none") +
  ggplot2::scale_colour_manual(values = tip_cols, name = NULL) +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 3.4))) +
  ggplot2::coord_fixed(ratio = 1, xlim = c(xr[1] - mx, xr[2] + mx), ylim = c(yr[1] - my, yr[2] + my), clip = "off") +
  ggplot2::labs(title = title_txt) +
  ggplot2::theme_void(base_family = font_fam) +
  ggplot2::theme(
    plot.title = ggplot2::element_text(size = 9.6, face = "bold", hjust = 0.5, colour = "#111111"),
    legend.position = "right",
    legend.text = ggplot2::element_text(family = font_fam, face = "bold", size = 8.0, colour = "#111111"),
    legend.key.height = grid::unit(4.0, "mm"),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin = ggplot2::margin(8, 10, 8, 10)
  )

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 5.6
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 4.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
