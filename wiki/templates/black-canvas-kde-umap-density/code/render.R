#!/usr/bin/env Rscript
# ==============================================================================
# Template: black-canvas-kde-umap-density (Iron Law 7/8 Gold · Pure Canvas)
# Interface: render-umap-groups (cell_id, umap_1, umap_2, group; optional cluster)
# Black-canvas MASS::kde2d density UMAP grid + optional cluster dashed contours
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(MASS)
  library(viridis)
  library(patchwork)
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

csv_path <- file.path(data_dir, "render-umap-groups.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
req_cols <- c("cell_id", "umap_1", "umap_2", "group")
if (!all(req_cols %in% colnames(df))) {
  stop("Missing required columns in render-umap-groups.csv: ", paste(setdiff(req_cols, colnames(df)), collapse = ", "))
}
if (nrow(df) == 0L) stop("Input render-umap-groups.csv has 0 rows.")

df$cell_id <- as.character(df$cell_id)
if (any(duplicated(df$cell_id))) {
  stop("Duplicate cell_id keys detected in render-umap-groups.csv: count=", sum(duplicated(df$cell_id)))
}
df$x <- as.numeric(df$umap_1)
df$y <- as.numeric(df$umap_2)
df$group <- as.character(df$group)
df <- df[is.finite(df$x) & is.finite(df$y) & !is.na(df$group) & nzchar(df$group), , drop = FALSE]
if (nrow(df) < 5L) stop("Insufficient finite cells (<5) for 2D KDE density estimation.")

groups <- unique(df$group)
has_cl <- "cluster" %in% colnames(df) && any(!is.na(df$cluster) & nzchar(as.character(df$cluster)))
clusters <- if (has_cl) unique(as.character(df$cluster[!is.na(df$cluster) & nzchar(as.character(df$cluster))])) else character(0)

# Uniform square viewport across all tiles (Iron Law 8A <= 1% variance)
xr <- range(df$x); yr <- range(df$y)
span <- max(diff(xr), diff(yr), 1e-3) * 1.14
cx <- mean(xr); cy <- mean(yr)
xlims <- c(cx - span / 2, cx + span / 2)
ylims <- c(cy - span / 2, cy + span / 2)

safe_kde2d <- function(xv, yv, n_grid) {
  hx <- MASS::bandwidth.nrd(xv); if (!is.finite(hx) || hx <= 0) hx <- max(stats::sd(xv), span * 0.08, 1e-3)
  hy <- MASS::bandwidth.nrd(yv); if (!is.finite(hy) || hy <= 0) hy <- max(stats::sd(yv), span * 0.08, 1e-3)
  MASS::kde2d(xv, yv, h = c(hx, hy), n = n_grid, lims = c(xlims, ylims))
}

font_fam <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
vir_opt  <- if (!is.null(style$density_palette)) as.character(style$density_palette) else "magma"
kde_n    <- if (!is.null(style$kde_n)) max(50L, min(180L, as.integer(style$kde_n))) else 110L
c_lvl    <- if (!is.null(style$contour_level)) as.numeric(style$contour_level) else 0.14

cpal_raw <- unlist(style$contour_palette)
if (length(cpal_raw) < max(1L, length(clusters))) {
  cpal_raw <- grDevices::colorRampPalette(c("#A8C8E8", "#F4C2A1", "#B6CE82", "#C8A8D8", "#F4CA64"))(max(1L, length(clusters)))
}
cl_pal <- if (length(clusters) > 0L) setNames(cpal_raw[seq_along(clusters)], clusters) else character(0)

cl_contours <- NULL
if (has_cl) {
  cl_list <- lapply(clusters, function(cl) {
    sub <- df[as.character(df$cluster) == cl, , drop = FALSE]
    if (nrow(sub) < 10L) return(NULL)
    k <- safe_kde2d(sub$x, sub$y, 70L)
    mx <- max(k$z, na.rm = TRUE)
    if (!is.finite(mx) || mx <= 0) return(NULL)
    g <- expand.grid(x = k$x, y = k$y)
    g$z <- as.vector(k$z) / mx
    g$cluster <- cl
    g
  })
  cl_contours <- do.call(rbind, cl_list)
}

make_tile <- function(gname) {
  sub <- df[df$group == gname, , drop = FALSE]
  if (nrow(sub) < 5L) {
    return(ggplot2::ggplot() +
      ggplot2::annotate("text", x = cx, y = cy, label = paste0(gname, "\n(n<5)"), colour = "white", family = font_fam, size = 3.0) +
      ggplot2::coord_fixed(ratio = 1, xlim = xlims, ylim = ylims, expand = FALSE) +
      ggplot2::theme_void() +
      ggplot2::theme(panel.background = ggplot2::element_rect(fill = "#000004", colour = "#111111")))
  }
  k <- safe_kde2d(sub$x, sub$y, kde_n)
  mx <- max(k$z, na.rm = TRUE)
  gd <- expand.grid(x = k$x, y = k$y)
  gd$z <- if (is.finite(mx) && mx > 0) sqrt(pmax(as.vector(k$z) / mx, 0)) else 0

  p <- ggplot2::ggplot() +
    ggplot2::geom_raster(data = gd, ggplot2::aes(x = x, y = y, fill = z), interpolate = TRUE) +
    viridis::scale_fill_viridis(option = vir_opt, limits = c(0, 1), guide = "none") +
    ggplot2::coord_fixed(ratio = 1, xlim = xlims, ylim = ylims, expand = FALSE) +
    ggplot2::labs(title = gname) +
    ggplot2::theme_void(base_family = font_fam) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(family = font_fam, face = "bold", size = 9.2, hjust = 0, colour = "#111111", margin = ggplot2::margin(b = 2)),
      panel.background = ggplot2::element_rect(fill = "#000004", colour = "#111111", linewidth = 0.45),
      plot.margin = ggplot2::margin(3, 4, 3, 4)
    )
  if (!is.null(cl_contours) && nrow(cl_contours) > 0L) {
    for (cl in clusters) {
      cc <- cl_contours[cl_contours$cluster == cl, , drop = FALSE]
      if (nrow(cc) > 0L && max(cc$z, na.rm = TRUE) > c_lvl) {
        p <- p + ggplot2::geom_contour(
          data = cc, ggplot2::aes(x = x, y = y, z = z),
          breaks = c_lvl, colour = cl_pal[cl], linetype = "dashed", linewidth = 0.45
        )
      }
    }
  }
  p
}

tiles <- lapply(groups, make_tile)
# Legend tile (density bar + optional cluster key)
leg_df <- data.frame(y = seq(0, 1, length.out = 80), x = 0.22)
p_leg <- ggplot2::ggplot() +
  ggplot2::geom_tile(data = leg_df, ggplot2::aes(x = x, y = y * 0.68 + 0.10, fill = y), width = 0.20, height = 0.014) +
  viridis::scale_fill_viridis(option = vir_opt, guide = "none") +
  ggplot2::annotate("text", x = 0.08, y = 0.92, label = "Cell density", hjust = 0, family = font_fam, fontface = "bold", size = 2.9) +
  ggplot2::annotate("text", x = 0.36, y = 0.76, label = "High", hjust = 0, family = font_fam, fontface = "bold", size = 2.6) +
  ggplot2::annotate("text", x = 0.36, y = 0.12, label = "Low", hjust = 0, family = font_fam, fontface = "bold", size = 2.6)

if (length(clusters) > 0L) {
  y_seq <- seq(0.74, 0.14, length.out = max(2L, length(clusters)))[seq_along(clusters)]
  cl_leg <- data.frame(cl = clusters, y = y_seq, col = unname(cl_pal[clusters]), stringsAsFactors = FALSE)
  p_leg <- p_leg +
    ggplot2::annotate("text", x = 0.82, y = 0.92, label = "Cluster", hjust = 0, family = font_fam, fontface = "bold", size = 2.9) +
    ggplot2::geom_tile(data = cl_leg, ggplot2::aes(x = 0.89, y = y), fill = cl_leg$col, width = 0.13, height = min(0.10, 0.55 / length(clusters))) +
    ggplot2::geom_text(data = cl_leg, ggplot2::aes(x = 1.00, y = y, label = cl), hjust = 0, family = font_fam, fontface = "bold", size = 2.6)
}
p_leg <- p_leg +
  ggplot2::coord_cartesian(xlim = c(0.05, 1.75), ylim = c(0, 1.04), expand = FALSE) +
  ggplot2::theme_void(base_family = font_fam) +
  ggplot2::theme(plot.margin = ggplot2::margin(6, 4, 4, 4))

all_tiles <- c(tiles, list(p_leg))
ncol_val <- if (!is.null(style$ncol)) min(length(all_tiles), max(1L, as.integer(style$ncol))) else min(length(all_tiles), 2L)
nrow_val <- ceiling(length(all_tiles) / ncol_val)

p_all <- patchwork::wrap_plots(all_tiles, ncol = ncol_val) &
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.2, ncol_val * 3.1)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.6, nrow_val * 2.85)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_all, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_all, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_all, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
