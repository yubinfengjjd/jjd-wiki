#!/usr/bin/env Rscript
# ==============================================================================
# Template: outlier-free-classic-grouped-boxplot (Iron Law 7 Gold · Pure Canvas)
# Interface: pathway-score-table (entity_id, group, cell_type, pathway, score_ucell/...)
# Open theme_classic axes + subtle horizontal grid + hairline vertical separators + outlier.shape=NA
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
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

csv_path <- file.path(data_dir, "pathway-score-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
val_col <- if ("score_ucell" %in% colnames(df)) "score_ucell" else if ("score_aucell" %in% colnames(df)) "score_aucell" else if ("score_ssgsea" %in% colnames(df)) "score_ssgsea" else stop("No score column found")

df$feature <- gsub("_", " ", as.character(df$pathway), fixed = TRUE)
df$grp     <- if ("cell_type" %in% colnames(df) && any(!is.na(df$cell_type))) as.character(df$cell_type) else as.character(df$group)
df$score   <- as.numeric(df[[val_col]])
df <- df[is.finite(df$score), , drop = FALSE]
stopifnot(nrow(df) >= 6L)

feat_ord <- if (!is.null(style$feature_levels) && length(style$feature_levels) > 0L) unlist(style$feature_levels) else unique(df$feature)
grp_ord  <- if (!is.null(style$group_levels) && length(style$group_levels) > 0L) unlist(style$group_levels) else unique(df$grp)

df$feature <- factor(df$feature, levels = feat_ord)
df$grp     <- factor(df$grp, levels = grp_ord)

# Compute whisker bounds strictly from Tukey fences (so extreme hidden outliers never compress the y-axis!)
whisk_df <- df %>%
  dplyr::group_by(feature, grp) %>%
  dplyr::summarise(
    q25 = stats::quantile(score, 0.25, na.rm = TRUE),
    q75 = stats::quantile(score, 0.75, na.rm = TRUE),
    iqr = q75 - q25,
    w_lo = min(score[score >= q25 - 1.5 * iqr], na.rm = TRUE),
    w_hi = max(score[score <= q75 + 1.5 * iqr], na.rm = TRUE),
    .groups = "drop"
  )
y_lo <- min(whisk_df$w_lo, na.rm = TRUE)
y_hi <- max(whisk_df$w_hi, na.rm = TRUE)
yspan <- max(1e-4, y_hi - y_lo)
y_lim <- c(y_lo - yspan * 0.05, y_hi + yspan * 0.08)
fmt_minus <- function(x) gsub("-", "\u2212", format(round(x, 2), trim = TRUE, scientific = FALSE))

base_pal <- c("#305882", "#C94B38", "#A8CF7A", "#8EB8D9", "#D9822B", "#7E57C2", "#3D8E75", "#A62B35")
pal_map  <- setNames(rep(base_pal, length.out = length(grp_ord)), grp_ord)

nf <- length(feat_ord); ng <- length(grp_ord)
max_f_ch <- max(nchar(feat_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.4, min(14.0, 1.8 + nf * max(0.38, ng * 0.11)))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.4, min(7.5, 3.0 + max_f_ch * 0.045))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
x_fs <- max(6.0, min(8.2, 7.8 - max(0, nf - 13) * 0.12 - max(0, max_f_ch - 20) * 0.05))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL
y_lab <- if (!is.null(style$ylab) && nzchar(as.character(style$ylab))) as.character(style$ylab) else "Function Scores"

vsep_x <- if (nf >= 2L) seq(1.5, nf - 0.5, by = 1) else numeric(0)

p <- ggplot2::ggplot(df, ggplot2::aes(x = feature, y = score, fill = grp)) +
  { if (length(vsep_x) > 0L) ggplot2::geom_vline(xintercept = vsep_x, colour = "#D5D8DD", linewidth = 0.35) else NULL } +
  ggplot2::geom_boxplot(
    position = ggplot2::position_dodge(width = 0.78),
    width = 0.66, outlier.shape = NA,
    colour = "#111111", linewidth = 0.42, fatten = 1.6
  ) +
  ggplot2::scale_fill_manual(values = pal_map, name = NULL) +
  ggplot2::coord_cartesian(ylim = y_lim) +
  ggplot2::scale_y_continuous(breaks = scales::pretty_breaks(n = 5), labels = fmt_minus) +
  ggplot2::guides(fill = ggplot2::guide_legend(nrow = 1, override.aes = list(colour = NA, linewidth = 0))) +
  ggplot2::labs(title = title_txt, x = NULL, y = y_lab) +
  ggplot2::theme_classic(base_size = 8.4, base_family = "sans") +
  ggplot2::theme(
    plot.background    = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.grid.major.y = ggplot2::element_line(colour = "#E5E7EB", linewidth = 0.35),
    panel.grid.major.x = ggplot2::element_blank(),
    panel.grid.minor   = ggplot2::element_blank(),
    axis.line          = ggplot2::element_line(colour = "#111111", linewidth = 0.58),
    axis.ticks         = ggplot2::element_line(colour = "#111111", linewidth = 0.48),
    axis.ticks.length  = grid::unit(2.4, "pt"),
    plot.title         = ggplot2::element_text(size = 9.2, face = "bold", colour = "#111111", hjust = 0.5),
    axis.text.x        = ggplot2::element_text(angle = 42, hjust = 1, size = x_fs, colour = "#111111"),
    axis.text.y        = ggplot2::element_text(size = 7.6, colour = "#111111"),
    axis.title.y       = ggplot2::element_text(size = 8.6, face = "bold", colour = "#111111"),
    legend.position    = "top",
    legend.key         = ggplot2::element_blank(),
    legend.key.width   = grid::unit(14, "pt"),
    legend.key.height  = grid::unit(7, "pt"),
    legend.text        = ggplot2::element_text(size = 7.8, colour = "#111111"),
    legend.margin      = ggplot2::margin(0, 0, 2, 0),
    plot.margin        = ggplot2::margin(6, 8, 6, max(8, round(max_f_ch * 1.15)))
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
