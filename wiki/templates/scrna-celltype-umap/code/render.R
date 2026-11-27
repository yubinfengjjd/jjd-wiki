#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(dplyr)
})

parse_cli <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  res <- list(data = NULL, out = NULL, style = NULL)
  i <- 1L
  while (i <= length(args)) {
    k <- args[i]
    if (k == "--data"  && i < length(args)) { res$data  <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--out"   && i < length(args)) { res$out   <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--style" && i < length(args)) { res$style <- args[i + 1L]; i <- i + 2L; next }
    i <- i + 1L
  }
  stopifnot(!is.null(res$data), !is.null(res$out))
  res
}

load_style <- function(style_path, defaults) {
  st <- defaults
  script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(script_arg) > 0L) {
    tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]), mustWork = FALSE)))
    sp_file <- file.path(tpl_root, "spec.json")
    if (file.exists(sp_file)) {
      sp <- jsonlite::fromJSON(sp_file, simplifyVector = TRUE)
      if (is.list(sp$style)) {
        for (nm in names(sp$style)) if (!is.null(sp$style[[nm]])) st[[nm]] <- sp$style[[nm]]
      }
    }
  }
  if (!is.null(style_path) && nzchar(style_path) && file.exists(style_path)) {
    ov <- jsonlite::fromJSON(style_path, simplifyVector = TRUE)
    if (is.list(ov)) {
      for (nm in names(ov)) if (!is.null(ov[[nm]])) st[[nm]] <- ov[[nm]]
    }
  }
  st
}

save_ggplot_all <- function(p, out_dir, width_in, height_in, dpi = 300L) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = width_in, height = height_in, dpi = dpi, bg = "white")
  grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
  grDevices::svg(file.path(out_dir, "figure.svg"), width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
}

pt2mm <- function(pt) pt / ggplot2::.pt

recycle_pal <- function(pal, n) {
  if (length(pal) >= n) return(pal[seq_len(n)])
  grDevices::colorRampPalette(pal)(n)
}

suppressPackageStartupMessages({
  library(ggrepel)
  library(tidydr)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width_in = 5.4, height_in = 4.6, dpi = 300,
  title = "",
  point_size = 0.65,
  point_alpha = 0.88,
  show_hull = FALSE,
  show_n_cells = TRUE,
  show_legend = FALSE,
  label_size = 9.4,
  group_levels = character(0),
  palette = c(
    "#4B89B9", "#E68A3E", "#44A07B", "#C84B4B", "#8C6BB1",
    "#D9B44A", "#3B93A3", "#D67A9E", "#6F99AD", "#20854E",
    "#B85C38", "#5C6BC0", "#7E6148", "#8491B4", "#E18727", "#74B8AF"
  ),
  font_size = 10.5
))

df <- utils::read.csv(file.path(cli$data, "render-umap-groups.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cell_id", "umap_1", "umap_2", "group") %in% colnames(df)))
df <- df[is.finite(df$umap_1) & is.finite(df$umap_2) & !is.na(df$group) & nzchar(trimws(as.character(df$group))), , drop = FALSE]
stopifnot(nrow(df) >= 3L)

obs_lvls <- unique(as.character(df$group))
req_lvls <- as.character(unlist(st$group_levels))
lvls <- if (length(req_lvls) > 0L && all(obs_lvls %in% req_lvls)) {
  req_lvls[req_lvls %in% obs_lvls]
} else {
  obs_lvls
}
df$group_f <- factor(as.character(df$group), levels = lvls)
n_grp <- length(lvls)
n_cells <- nrow(df)
pal <- stats::setNames(recycle_pal(unlist(st$palette), n_grp), lvls)

# Adaptive point size so dense vs sparse cohorts stay visually balanced
pt_sz <- as.numeric(st$point_size)
if (n_cells > 8000L) pt_sz <- min(pt_sz, 0.35)
if (n_cells < 600L)  pt_sz <- max(pt_sz, 1.05)

# Optional dashed convex hull per group
hull_df <- NULL
if (isTRUE(st$show_hull)) {
  hull_list <- lapply(lvls, function(g) {
    sub <- df[df$group_f == g, , drop = FALSE]
    if (nrow(sub) < 4L) return(NULL)
    idx <- grDevices::chull(sub$umap_1, sub$umap_2)
    sub[c(idx, idx[1]), c("umap_1", "umap_2", "group_f"), drop = FALSE]
  })
  hull_df <- dplyr::bind_rows(hull_list)
}

# Robust cluster centroid labels (median coordinates handle outliers & tiny clusters n=15!)
cent <- df %>%
  dplyr::group_by(group_f) %>%
  dplyr::summarise(
    x = stats::median(umap_1, na.rm = TRUE),
    y = stats::median(umap_2, na.rm = TRUE),
    n = dplyr::n(),
    .groups = "drop"
  )

xr <- range(df$umap_1, na.rm = TRUE)
yr <- range(df$umap_2, na.rm = TRUE)
xs <- max(diff(xr), 1e-6)
ys <- max(diff(yr), 1e-6)
max_ch <- max(nchar(lvls), 6L)

# Generous margin when many clusters or long labels (>=18 chars) to guarantee 0 clipping & 0 overlap
pad_x <- if (max_ch >= 16L || n_grp >= 10L) 0.16 else 0.08
pad_y <- if (n_grp >= 10L) 0.14 else 0.09
lbl_pt <- as.numeric(st$label_size)
if (n_grp >= 10L || max_ch >= 18L) lbl_pt <- min(lbl_pt, 7.8)
fs <- as.numeric(st$font_size)

p <- ggplot2::ggplot(df, ggplot2::aes(x = umap_1, y = umap_2, colour = group_f)) +
  ggplot2::geom_point(size = pt_sz, alpha = as.numeric(st$point_alpha), shape = 16, stroke = 0)

if (!is.null(hull_df) && nrow(hull_df) > 0L) {
  p <- p + ggplot2::geom_polygon(
    data = hull_df,
    ggplot2::aes(x = umap_1, y = umap_2, group = group_f, colour = group_f),
    fill = NA, linetype = "dashed", linewidth = 0.45, alpha = 0.85, inherit.aes = FALSE
  )
}

p <- p +
  ggrepel::geom_text_repel(
    data = cent,
    ggplot2::aes(x = x, y = y, label = as.character(group_f)),
    inherit.aes = FALSE,
    colour = "#111111",
    size = pt2mm(lbl_pt),
    fontface = "bold",
    family = "sans",
    bg.color = "white",
    bg.r = 0.16,
    force = if (n_grp >= 10L) 3.2 else 1.6,
    force_pull = 0.6,
    box.padding = if (n_grp >= 10L) 0.30 else 0.22,
    point.padding = 0.10,
    min.segment.length = 0.25,
    segment.size = 0.32,
    segment.colour = "#444444",
    max.overlaps = Inf,
    seed = 42L
  )

if (isTRUE(st$show_n_cells)) {
  n_lbl <- paste0("n = ", format(n_cells, big.mark = ","), " cells")
  p <- p + ggplot2::annotate(
    "text",
    x = xr[1] - pad_x * 0.72 * xs,
    y = yr[2] + pad_y * 0.75 * ys,
    label = n_lbl, hjust = 0, vjust = 1,
    fontface = "bold.italic", size = pt2mm(fs * 0.92), colour = "#111111"
  )
}

p <- p +
  ggplot2::scale_colour_manual(values = pal, name = NULL) +
  ggplot2::scale_x_continuous(limits = c(xr[1] - pad_x * xs, xr[2] + pad_x * xs), expand = c(0.01, 0.01)) +
  ggplot2::scale_y_continuous(limits = c(yr[1] - pad_y * ys, yr[2] + pad_y * ys), expand = c(0.01, 0.01)) +
  ggplot2::labs(title = if (nzchar(st$title)) st$title else NULL, x = "UMAP_1", y = "UMAP_2") +
  tidydr::theme_dr(
    xlength = 0.22, ylength = 0.22,
    arrow = grid::arrow(length = grid::unit(0.08, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    legend.position   = if (isTRUE(st$show_legend)) "right" else "none",
    legend.text       = ggplot2::element_text(size = fs * 0.86, colour = "#111111"),
    legend.key.height = grid::unit(12, "pt"),
    panel.grid        = ggplot2::element_blank(),
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.title        = ggplot2::element_text(size = fs * 0.92, face = "bold", colour = "#111111"),
    plot.title        = ggplot2::element_text(size = fs * 1.15, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 4)),
    plot.margin       = ggplot2::margin(10, 10, 8, 10)
  ) +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 3.0, alpha = 1)))

w_use <- as.numeric(st$width_in)
h_use <- as.numeric(st$height_in)
if (n_grp >= 10L || max_ch >= 18L) {
  w_use <- max(w_use, 6.4)
  h_use <- max(h_use, 5.2)
}
if (isTRUE(st$show_legend)) w_use <- w_use + 1.4
save_ggplot_all(p, cli$out, w_use, h_use, as.integer(st$dpi))
