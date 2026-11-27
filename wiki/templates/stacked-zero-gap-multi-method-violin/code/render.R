#!/usr/bin/env Rscript
# ==============================================================================
# Template: stacked-zero-gap-multi-method-violin (Iron Law 7 Gold)
# Interface: pathway-score-table (entity_id, group, cell_type, pathway=method, score_ucell/...)
# Zero-gap stacked filled violins across arbitrary algorithms with independent free y-scales
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggtext)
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

df$method  <- as.character(df$pathway)
df$subtype <- if ("cell_type" %in% colnames(df) && any(!is.na(df$cell_type))) as.character(df$cell_type) else as.character(df$group)
df$score   <- as.numeric(df[[val_col]])
df <- df[is.finite(df$score), , drop = FALSE]
stopifnot(nrow(df) >= 6L)

meth_ord <- if (!is.null(style$method_levels) && length(style$method_levels) > 0L) unlist(style$method_levels) else unique(df$method)
sub_ord  <- if (!is.null(style$group_levels) && length(style$group_levels) > 0L) unlist(style$group_levels) else unique(df$subtype)

df$method  <- factor(df$method, levels = meth_ord)
df$subtype <- factor(df$subtype, levels = sub_ord)

hi_groups <- if (!is.null(style$highlight_groups)) unlist(style$highlight_groups) else character(0)
base_pal <- c("#4B52E8", "#CF3937", "#75995C", "#ECE68D", "#446880", "#D9822B", "#7E57C2", "#4A9AB5")
pal_map  <- setNames(rep(base_pal, length.out = length(sub_ord)), sub_ord)

fmt_md <- function(nm, is_hi) {
  lbl <- gsub("\\+", "<sup>+</sup>", nm)
  if (is_hi) paste0("<b style='color:#C63B2B'>", lbl, "</b>") else paste0("<b>", lbl, "</b>")
}
x_lbl_md <- setNames(vapply(sub_ord, function(s) fmt_md(s, s %in% hi_groups), character(1)), sub_ord)

interior_breaks <- function(lims) {
  span <- diff(lims)
  if (!is.finite(span) || span <= 0) return(lims[1])
  cand <- scales::pretty_breaks(n = 3)(lims)
  cand <- cand[cand > lims[1] + 0.15 * span & cand < lims[2] - 0.15 * span]
  if (length(cand) == 0L) round(mean(lims), 2) else cand
}
fmt_minus <- function(x) gsub("-", "\u2212", format(round(x, 2), trim = TRUE, scientific = FALSE))

nm <- length(meth_ord); ns <- length(sub_ord)
max_m_ch <- max(nchar(meth_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.8, min(11.5, 3.4 + ns * 0.72 + max_m_ch * 0.08))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.8, min(10.5, 1.4 + nm * 0.88))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
strip_fs <- max(9.5, min(14.0, 13.5 - max(0, max_m_ch - 14) * 0.20 - max(0, nm - 5) * 0.5))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL
y_lab <- if (!is.null(style$ylab) && nzchar(as.character(style$ylab))) as.character(style$ylab) else "Expression Level"

p <- ggplot2::ggplot(df, ggplot2::aes(x = subtype, y = score, fill = subtype)) +
  ggplot2::geom_violin(trim = TRUE, scale = "width", width = 0.84, colour = "#222222", linewidth = 0.50) +
  ggplot2::facet_grid(method ~ ., scales = "free_y") +
  ggplot2::scale_fill_manual(values = pal_map, name = "Cluster") +
  ggplot2::scale_x_discrete(labels = x_lbl_md) +
  ggplot2::scale_y_continuous(breaks = interior_breaks, labels = fmt_minus, expand = ggplot2::expansion(mult = c(0.08, 0.08))) +
  ggplot2::labs(title = title_txt, x = NULL, y = y_lab) +
  ggplot2::theme_classic(base_size = 10.5, base_family = "sans") +
  ggplot2::theme(
    plot.background    = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.border       = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.85),
    axis.line          = ggplot2::element_blank(),
    axis.ticks         = ggplot2::element_line(colour = "#111111", linewidth = 0.70),
    axis.ticks.length  = grid::unit(3.2, "pt"),
    panel.spacing      = grid::unit(0, "pt"),
    plot.title         = ggplot2::element_text(size = 13.5, face = "bold", colour = "#111111", hjust = 0.5, margin = ggplot2::margin(b = 6)),
    strip.background   = ggplot2::element_blank(),
    strip.text.y.right = ggplot2::element_text(angle = 0, hjust = 0, face = "bold", size = strip_fs, colour = "#111111", margin = ggplot2::margin(l = 6, r = 4)),
    axis.text.x        = ggtext::element_markdown(angle = 40, hjust = 1, vjust = 1, size = 10.2),
    axis.text.y        = ggplot2::element_text(size = 8.6, colour = "#111111"),
    axis.title.y       = ggplot2::element_text(size = 11.8, face = "bold", colour = "#111111", margin = ggplot2::margin(r = 6)),
    legend.position    = "right",
    legend.key.size    = grid::unit(12.0, "pt"),
    legend.key         = ggplot2::element_rect(colour = "#111111", linewidth = 0.45),
    legend.title       = ggplot2::element_text(size = 10.8, face = "bold", colour = "#111111"),
    legend.text        = ggplot2::element_text(size = 9.6, colour = "#111111"),
    plot.margin        = ggplot2::margin(8, 6, 8, 8)
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
