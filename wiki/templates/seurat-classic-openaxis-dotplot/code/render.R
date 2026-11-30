#!/usr/bin/env Rscript
# Template: seurat-classic-openaxis-dotplot (Iron Law 6/7/8 Gold)
# Interface: render-dotplot-long.csv (group, feature, avg_expr, pct_expr)
# Classic single-frame open L-axis Seurat::DotPlot style (distinct from multi-box faceted dotplot!)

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

csv_path <- file.path(data_dir, "render-dotplot-long.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("group", "feature", "avg_expression", "pct_expressed") %in% colnames(df)))
df$group <- factor(as.character(df$group), levels = rev(unique(as.character(df$group))))
df$feature <- factor(as.character(df$feature), levels = unique(as.character(df$feature)))
df$avg_expr <- as.numeric(df$avg_expression)
df$pct_expr <- as.numeric(df$pct_expressed)

if (isTRUE(style$scale_z)) {
  df <- df %>% dplyr::group_by(feature) %>% dplyr::mutate(val_plot = as.numeric(scale(avg_expr))) %>% dplyr::ungroup()
  df$val_plot[!is.finite(df$val_plot)] <- 0
  df$val_plot <- pmax(pmin(df$val_plot, 2.5), -2.5)
  col_title <- "Average Expression\n(Scaled)"
} else {
  df$val_plot <- df$avg_expr
  col_title <- "Average Expression"
}

ng <- length(levels(df$group)); nf <- length(levels(df$feature))
max_g <- max(nchar(levels(df$group))); max_f <- max(nchar(levels(df$feature)))
y_fs <- max(6.0, min(8.2, 8.4 - max(0, ng - 12) * 0.08 - max(0, max_g - 18) * 0.06))
x_fs <- max(5.6, min(8.0, 8.2 - max(0, nf - 24) * 0.07))

p <- ggplot2::ggplot(df, ggplot2::aes(x = feature, y = group, colour = val_plot, size = pct_expr)) +
  ggplot2::geom_point() +
  ggplot2::scale_colour_gradientn(colours = c("#D9D9D9", "#74ADD1", "#313695"), name = col_title) +
  ggplot2::scale_size_continuous(range = c(0.8, 4.8), name = "Percent Expressed") +
  ggplot2::labs(x = "Features", y = "Identity") +
  ggplot2::theme_classic(base_size = 8.6) +
  ggplot2::theme(
    axis.line = ggplot2::element_line(colour = "#111111", linewidth = 0.60),
    axis.ticks = ggplot2::element_line(colour = "#111111", linewidth = 0.45),
    axis.text.x = ggplot2::element_text(angle = 45, hjust = 1, vjust = 1, size = x_fs, face = "italic", colour = "#111111"),
    axis.text.y = ggplot2::element_text(size = y_fs, colour = "#111111"),
    axis.title = ggplot2::element_text(size = 8.2, colour = "#111111"),
    legend.position = "right",
    legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
    legend.text = ggplot2::element_text(size = 6.4),
    plot.margin = ggplot2::margin(6, 8, 6, 6)
  ) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(barwidth = grid::unit(0.26, "cm"), barheight = grid::unit(1.6, "cm"), frame.colour = "#111111", frame.linewidth = 0.35))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(5.2, min(13.0, 2.2 + max_g * 0.06 + nf * 0.24))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.2, min(7.8, 1.4 + max_f * 0.045 + ng * 0.28))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
