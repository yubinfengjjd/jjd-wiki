#!/usr/bin/env Rscript
# Template: classic-grouped-boxplot-outliers-bh (Iron Law 7/8 Gold)
# Primary method: immune-infiltration-tme
# Interface: render-grouped-values.csv (+ optional precomputed BH Q column `q_value` or companion `bh_stats.csv` with strict group parity assertion!)

suppressPackageStartupMessages({
  library(ggplot2)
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

csv_path <- file.path(data_dir, "render-grouped-values.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("celltype", "group", "value") %in% colnames(df)))
df$feature <- if ("feature" %in% colnames(df)) as.character(df$feature) else as.character(df$celltype)
df$group <- as.character(df$group)
df$value <- as.numeric(df$value)
df <- df[is.finite(df$value), , drop = FALSE]

feat_ord <- unique(df$feature)
grp_ord  <- unique(df$group)
df$feature <- factor(df$feature, levels = feat_ord)
df$group   <- factor(df$group, levels = grp_ord)

# Consume precomputed BH Q if provided (and assert group/feature parity with plot table!)
stats_csv <- file.path(data_dir, "bh_stats.csv")
if (file.exists(stats_csv)) {
  st <- as.data.frame(readr::read_csv(stats_csv, show_col_types = FALSE))
  fcol <- if ("feature" %in% colnames(st)) "feature" else "celltype"
  stopifnot(fcol %in% colnames(st), "q_value" %in% colnames(st))
  st$feature <- as.character(st[[fcol]])
  stopifnot(setequal(st$feature, feat_ord))
  if (all(c("group1", "group2") %in% colnames(st))) {
    stopifnot(all(as.character(st$group1) %in% grp_ord), all(as.character(st$group2) %in% grp_ord))
  }
  stat_df <- st %>% dplyr::select(feature, q_value) %>% dplyr::distinct()
} else if ("q_value" %in% colnames(df)) {
  stat_df <- df %>% dplyr::group_by(feature) %>% dplyr::summarise(q_value = dplyr::first(as.numeric(q_value)), .groups = "drop")
  stat_df$feature <- as.character(stat_df$feature)
} else {
  # Live BH fallback strictly computed on the exact plotted groups
  pvals <- vapply(feat_ord, function(ft) {
    sub <- df[df$feature == ft, , drop = FALSE]
    if (length(unique(sub$group)) == 2L) {
      stats::wilcox.test(value ~ group, data = sub)$p.value
    } else {
      stats::kruskal.test(value ~ group, data = sub)$p.value
    }
  }, numeric(1))
  stat_df <- data.frame(feature = feat_ord, q_value = stats::p.adjust(pvals, method = "BH"), stringsAsFactors = FALSE)
}

star_fn <- function(q) ifelse(!is.finite(q), "", ifelse(q < 1e-4, "****", ifelse(q < 1e-3, "***", ifelse(q < 1e-2, "**", ifelse(q < 0.05, "*", "ns")))))
stat_df$label <- star_fn(stat_df$q_value)
stat_df$feature <- factor(stat_df$feature, levels = feat_ord)

yr <- df %>% dplyr::group_by(feature) %>% dplyr::summarise(ymax = max(value, na.rm = TRUE), ymin = min(value, na.rm = TRUE), .groups = "drop")
yr$span <- pmax(yr$ymax - yr$ymin, 0.5)
annot <- dplyr::left_join(stat_df, yr, by = "feature")
annot$y_pos <- annot$ymax + 0.10 * annot$span
annot$y_top <- annot$ymax + 0.24 * annot$span
annot$x_mid <- (length(grp_ord) + 1) / 2

pal_g <- c("#1B7837", "#E66101", "#3C5488", "#8C564B")[seq_len(length(grp_ord))]
names(pal_g) <- grp_ord

nf <- length(feat_ord)
ncol_v <- if (!is.null(style$ncol)) as.integer(style$ncol) else min(4L, max(2L, ceiling(nf / 2)))
nrow_v <- ceiling(nf / ncol_v)

p <- ggplot2::ggplot(df, ggplot2::aes(x = group, y = value, fill = group)) +
  ggplot2::geom_boxplot(width = 0.62, colour = "#111111", linewidth = 0.45,
                        outlier.shape = 16, outlier.size = 1.0, outlier.colour = "#111111", outlier.alpha = 0.85) +
  ggplot2::geom_text(data = annot, ggplot2::aes(x = x_mid, y = y_pos, label = label), inherit.aes = FALSE,
                     size = 3.0, fontface = "bold", colour = "#111111") +
  ggplot2::geom_blank(data = annot, ggplot2::aes(x = x_mid, y = y_top), inherit.aes = FALSE) +
  ggplot2::scale_fill_manual(values = pal_g) +
  ggplot2::facet_wrap(~ feature, ncol = ncol_v, scales = "free_y") +
  ggplot2::labs(x = NULL, y = if (!is.null(style$y_lab)) as.character(style$y_lab) else "Expression") +
  ggplot2::theme_classic(base_size = 8.4) +
  ggplot2::theme(
    strip.background = ggplot2::element_blank(),
    strip.text = ggplot2::element_text(size = 8.4, face = "bold", colour = "#111111"),
    axis.line = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
    axis.ticks = ggplot2::element_line(colour = "#111111", linewidth = 0.45),
    axis.text = ggplot2::element_text(size = 7.4, colour = "#111111"),
    axis.title.y = ggplot2::element_text(size = 8.0, colour = "#111111"),
    legend.position = "none",
    panel.spacing = grid::unit(0.32, "cm"),
    plot.margin = ggplot2::margin(6, 8, 6, 6)
  )

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.8, ncol_v * 1.45)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.2, nrow_v * 1.85)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
