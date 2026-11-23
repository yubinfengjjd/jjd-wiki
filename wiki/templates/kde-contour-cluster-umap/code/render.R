suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(MASS); library(viridis); library(patchwork); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "kde_umap_cells.csv"), show_col_types = FALSE)
qx <- as.numeric(stats::quantile(df$UMAP_1, c(0.01, 0.99), na.rm = TRUE))
qy <- as.numeric(stats::quantile(df$UMAP_2, c(0.01, 0.99), na.rm = TRUE))
dx <- max(diff(qx), 1e-6); dy <- max(diff(qy), 1e-6)
xlims <- c(qx[1] - 0.08 * dx, qx[2] + 0.08 * dx)
ylims <- c(qy[1] - 0.08 * dy, qy[2] + 0.08 * dy)

clusters <- unique(as.character(df$cluster))
cl_pal <- setNames(rep(c("#F4A7B9", "#8FB6DF", "#96CC96", "#F2C078", "#C8A6D4", "#E68A73"), length.out = length(clusters)), clusters)

out_c <- list(); cid <- 0L
for (g in clusters) {
  sub <- df[df$cluster == g, , drop = FALSE]
  if (nrow(sub) < 10) next
  hx <- max(suppressWarnings(MASS::bandwidth.nrd(sub$UMAP_1)), diff(xlims) * 0.10, na.rm = TRUE)
  hy <- max(suppressWarnings(MASS::bandwidth.nrd(sub$UMAP_2)), diff(ylims) * 0.10, na.rm = TRUE)
  kd <- MASS::kde2d(sub$UMAP_1, sub$UMAP_2, h = c(hx, hy), n = 100L, lims = c(xlims, ylims))
  cls <- grDevices::contourLines(kd$x, kd$y, kd$z, levels = max(kd$z) * 0.22)
  for (cl in cls) {
    if (length(cl$x) < 6) next
    cid <- cid + 1L
    out_c[[cid]] <- data.frame(UMAP_1 = cl$x, UMAP_2 = cl$y, contour_id = paste0(g, "_", cid), cluster = g)
  }
}
contour_df <- dplyr::bind_rows(out_c)

conds <- unique(as.character(df$condition))
plist <- lapply(seq_along(conds), function(i) {
  cd <- conds[i]
  sub <- df[df$condition == cd, , drop = FALSE]
  hx <- max(suppressWarnings(MASS::bandwidth.nrd(sub$UMAP_1)), diff(xlims) * 0.09, na.rm = TRUE)
  hy <- max(suppressWarnings(MASS::bandwidth.nrd(sub$UMAP_2)), diff(ylims) * 0.09, na.rm = TRUE)
  kd <- MASS::kde2d(sub$UMAP_1, sub$UMAP_2, h = c(hx, hy), n = 160L, lims = c(xlims, ylims))
  kdf <- expand.grid(x = kd$x, y = kd$y)
  kdf$z <- as.vector(kd$z) / max(kd$z, 1e-12)
  ggplot2::ggplot(kdf, ggplot2::aes(x = x, y = y, fill = z)) +
    ggplot2::geom_raster(interpolate = TRUE) +
    viridis::scale_fill_viridis(option = "magma", limits = c(0, 1), name = "Cell density",
                                breaks = c(0, 1), labels = c("Low", "High")) +
    ggplot2::geom_path(data = contour_df, ggplot2::aes(x = UMAP_1, y = UMAP_2, group = contour_id, color = cluster),
                       inherit.aes = FALSE, linetype = "dashed", linewidth = 0.55) +
    ggplot2::scale_color_manual(values = cl_pal, name = "Cluster") +
    ggplot2::coord_cartesian(xlim = xlims, ylim = ylims, expand = FALSE) +
    ggplot2::labs(title = cd) +
    ggplot2::theme_void(base_family = "serif") +
    ggplot2::theme(
      plot.title = ggplot2::element_text(family = "serif", face = "bold", size = 10, hjust = 0.5, margin = ggplot2::margin(b = 3)),
      panel.background = ggplot2::element_rect(fill = "#000004", color = NA),
      legend.title = ggplot2::element_text(family = "serif", face = "bold", size = 8.5),
      legend.text = ggplot2::element_text(family = "serif", face = "bold", size = 8),
      plot.margin = ggplot2::margin(4, 4, 4, 4)
    )
})

p <- patchwork::wrap_plots(plist, nrow = 1) +
  patchwork::plot_layout(guides = "collect") +
  patchwork::plot_annotation(
    title = title_txt,
    theme = ggplot2::theme(plot.title = ggplot2::element_text(family = "serif", face = "bold", size = 11.5, hjust = 0.5))
  )


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
