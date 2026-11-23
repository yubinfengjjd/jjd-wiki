suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(readr); library(jsonlite)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 7.2
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 5.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title)) as.character(style$title) else ""

theme_jtm_serif <- function(base_size = 9.0) {
  ggplot2::theme_classic(base_size = base_size, base_family = "serif") +
    ggplot2::theme(
      text = ggplot2::element_text(color = "black", family = "serif"),
      axis.line = ggplot2::element_line(color = "black", linewidth = 0.65),
      axis.ticks = ggplot2::element_line(color = "black", linewidth = 0.55),
      axis.text = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.6),
      axis.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size + 0.4),
      plot.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size + 1.2, hjust = 0.5),
      legend.background = ggplot2::element_blank(),
      legend.key = ggplot2::element_blank(),
      legend.text = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.8),
      legend.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.3),
      plot.background = ggplot2::element_rect(fill = "white", color = NA),
      panel.background = ggplot2::element_rect(fill = "white", color = NA)
    )
}

df <- readr::read_csv(file.path(data_dir, "condition_contour_umap.csv"), show_col_types = FALSE)
conds <- unique(as.character(df$condition))
pal <- setNames(rep(c("#F0B7B7", "#7D95C4", "#A9D18E", "#4E9A51", "#C6A4D4", "#F5D0A9"), length.out = length(conds)), conds)
qx <- as.numeric(stats::quantile(df$UMAP_1, c(0.01, 0.99), na.rm = TRUE))
qy <- as.numeric(stats::quantile(df$UMAP_2, c(0.01, 0.99), na.rm = TRUE))
dx <- max(diff(qx), 1e-6); dy <- max(diff(qy), 1e-6)
x0 <- qx[1] - 0.08 * dx; y0 <- qy[1] - 0.08 * dy
arr <- ggplot2::arrow(length = ggplot2::unit(0.16, "cm"), type = "closed")

p <- ggplot2::ggplot(df, ggplot2::aes(x = UMAP_1, y = UMAP_2, color = condition, fill = condition)) +
  ggplot2::stat_density_2d_filled(alpha = 0.22, contour_var = "ndensity", breaks = seq(0.18, 1.0, length.out = 6), show.legend = FALSE) +
  ggplot2::stat_density_2d(linewidth = 0.58, bins = 6, alpha = 0.90) +
  ggplot2::scale_color_manual(values = pal, name = "Condition") +
  ggplot2::scale_fill_manual(values = pal, guide = "none") +
  ggplot2::annotate("segment", x = x0, y = y0, xend = x0 + 0.24 * dx, yend = y0, linewidth = 0.65, color = "black", arrow = arr) +
  ggplot2::annotate("segment", x = x0, y = y0, xend = x0, yend = y0 + 0.24 * dy, linewidth = 0.65, color = "black", arrow = arr) +
  ggplot2::annotate("text", x = x0 + 0.12 * dx, y = y0 - 0.06 * dy, label = "UMAP1", size = 3.2, fontface = "bold", family = "serif") +
  ggplot2::annotate("text", x = x0 - 0.06 * dx, y = y0 + 0.12 * dy, label = "UMAP2", size = 3.2, fontface = "bold", family = "serif", angle = 90) +
  ggplot2::coord_fixed(ratio = dx / dy, xlim = c(x0 - 0.10 * dx, qx[2] + 0.08 * dx), ylim = c(y0 - 0.10 * dy, qy[2] + 0.08 * dy), clip = "off") +
  ggplot2::labs(title = title_txt) +
  ggplot2::theme_void(base_family = "serif") +
  ggplot2::theme(
    plot.title = ggplot2::element_text(family = "serif", face = "bold", size = 11.5, hjust = 0.5, margin = ggplot2::margin(b = 6)),
    legend.position = "right",
    legend.title = ggplot2::element_text(family = "serif", face = "bold", size = 9.5),
    legend.text = ggplot2::element_text(family = "serif", face = "bold", size = 9.0),
    plot.background = ggplot2::element_rect(fill = "white", color = NA),
    plot.margin = ggplot2::margin(8, 12, 8, 8)
  )


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
