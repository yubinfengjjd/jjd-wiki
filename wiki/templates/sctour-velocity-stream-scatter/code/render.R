#!/usr/bin/env Rscript
# Template: sctour-velocity-stream-scatter (Iron Law 7/8 Gold)
# Interface: rna-velocity-embedding-table.csv (cell_id, dim1, dim2, vx, vy, pseudotime, [cluster])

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

csv_path <- file.path(data_dir, "rna-velocity-embedding-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cell_id", "dim1", "dim2", "vx", "vy", "pseudotime") %in% colnames(df)))
for (cc in c("dim1","dim2","vx","vy","pseudotime")) df[[cc]] <- as.numeric(df[[cc]])
df <- df[is.finite(df$dim1) & is.finite(df$dim2) & is.finite(df$vx) & is.finite(df$vy), , drop = FALSE]

grid_n <- if (!is.null(style$grid_n)) as.integer(style$grid_n) else 15L
xr <- range(df$dim1); yr <- range(df$dim2)
dx <- diff(xr) / grid_n; dy <- diff(yr) / grid_n
gx <- seq(xr[1] + 0.5 * dx, xr[2] - 0.5 * dx, length.out = grid_n)
gy <- seq(yr[1] + 0.5 * dy, yr[2] - 0.5 * dy, length.out = grid_n)
grd <- expand.grid(x = gx, y = gy)
sx <- 0.85 * dx; sy <- 0.85 * dy

ux <- numeric(nrow(grd)); uy <- numeric(nrow(grd)); dens <- numeric(nrow(grd))
for (k in seq_len(nrow(grd))) {
  w <- exp(-0.5 * (((df$dim1 - grd$x[k]) / sx)^2 + ((df$dim2 - grd$y[k]) / sy)^2))
  sw <- sum(w)
  dens[k] <- sw
  if (sw > 1.5) {
    ux[k] <- sum(w * df$vx) / sw
    uy[k] <- sum(w * df$vy) / sw
  }
}
keep <- dens >= max(1.5, quantile(dens[dens > 0], 0.25)) & (sqrt(ux^2 + uy^2) > 1e-8)
arr <- data.frame(x = grd$x[keep], y = grd$y[keep], ux = ux[keep], uy = uy[keep])
mag <- sqrt(arr$ux^2 + arr$uy^2)
q90 <- as.numeric(quantile(mag, 0.90, na.rm = TRUE))
scale_len <- 0.78 * min(dx, dy) / max(q90, 1e-6)
arr$xend <- arr$x + pmin(mag, q90 * 1.25) * (arr$ux / mag) * scale_len
arr$yend <- arr$y + pmin(mag, q90 * 1.25) * (arr$uy / mag) * scale_len

p <- ggplot2::ggplot(df, ggplot2::aes(dim1, dim2, colour = pseudotime)) +
  ggplot2::geom_point(size = 0.75, alpha = 0.82, stroke = 0) +
  ggplot2::scale_colour_gradientn(colours = c("#3B0F70","#8C2981","#DE4968","#FE9F6D","#FCFDBF"), name = "Pseudotime") +
  ggplot2::geom_segment(
    data = arr, aes(x = x, y = y, xend = xend, yend = yend),
    inherit.aes = FALSE, colour = "#111111", linewidth = 0.45,
    arrow = grid::arrow(type = "closed", length = grid::unit(0.11, "cm"))
  ) +
  ggplot2::labs(x = "Latent_1", y = "Latent_2") +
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

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 4.8
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 4.0
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
