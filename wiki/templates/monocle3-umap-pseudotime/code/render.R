#!/usr/bin/env Rscript
# Template: monocle3-umap-pseudotime (Iron Law 7/8 Gold)
# Interface: pseudotime-trajectory-table.csv (cell_id, dim1, dim2, pseudotime, branch_state)

suppressPackageStartupMessages({
  library(ggplot2)
  library(tidydr)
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

csv_path <- file.path(data_dir, "pseudotime-trajectory-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cell_id", "dim1", "dim2", "pseudotime") %in% colnames(df)))
df$dim1 <- as.numeric(df$dim1); df$dim2 <- as.numeric(df$dim2)
df$pseudotime <- suppressWarnings(as.numeric(df$pseudotime))
df$pseudotime[!is.finite(df$pseudotime)] <- NA_real_
df <- df[is.finite(df$dim1) & is.finite(df$dim2), , drop = FALSE]

df_na <- df[is.na(df$pseudotime), , drop = FALSE]
df_ok <- df[!is.na(df$pseudotime), , drop = FALSE]
df_ok <- df_ok[order(df_ok$pseudotime), , drop = FALSE]

p <- ggplot2::ggplot() +
  ggplot2::geom_point(data = df_na, aes(dim1, dim2), colour = "#D9D9D9", size = 0.72, alpha = 0.7, stroke = 0) +
  ggplot2::geom_point(data = df_ok, aes(dim1, dim2, colour = pseudotime), size = 0.78, alpha = 0.90, stroke = 0) +
  ggplot2::scale_colour_gradientn(
    colours = c("#276419", "#7FBC41", "#F7F7F7", "#DE77AE", "#8E0152"),
    name = "Pseudotime"
  ) +
  ggplot2::labs(x = "UMAP_1", y = "UMAP_2") +
  tidydr::theme_dr(xlength = 0.18, ylength = 0.18, arrow = grid::arrow(length = grid::unit(0.14, "cm"), type = "closed")) +
  ggplot2::theme(
    panel.grid = ggplot2::element_blank(),
    axis.title = ggplot2::element_text(size = 7.8, colour = "#111111"),
    legend.position = "right",
    legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
    legend.text = ggplot2::element_text(size = 6.2),
    plot.margin = ggplot2::margin(6, 6, 6, 6)
  ) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(barwidth = grid::unit(0.26, "cm"), barheight = grid::unit(1.9, "cm"), frame.colour = "#111111", frame.linewidth = 0.35))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 4.6
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 3.9
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
