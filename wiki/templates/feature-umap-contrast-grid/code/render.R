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
  library(patchwork)
  library(scales)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width_in = 10.2, height_in = 5.4, dpi = 300,
  title = "",
  palette_mode = "teal_navy",
  ncol = 4,
  genes = character(0),
  dot_size = 1.05,
  winsor_q = 1.0,
  font_size = 10.2
))

df <- utils::read.csv(file.path(cli$data, "render-umap-feature-long.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cell_id", "umap_1", "umap_2", "group", "feature", "value") %in% colnames(df)))
df <- df[is.finite(df$umap_1) & is.finite(df$umap_2) & is.finite(df$value) & !is.na(df$feature), , drop = FALSE]
stopifnot(nrow(df) >= 3L)

obs_feats <- unique(as.character(df$feature))
req_feats <- as.character(unlist(st$genes))
feats <- if (length(req_feats) > 0L && any(req_feats %in% obs_feats)) {
  req_feats[req_feats %in% obs_feats]
} else {
  obs_feats
}
n_f <- length(feats)
stopifnot(n_f >= 1L)

pal_mode <- tolower(as.character(st$palette_mode))
pal_cols <- if (pal_mode == "spectral" || pal_mode == "module_spectral") {
  c("#3288BD", "#66C2A5", "#E6F598", "#FDAE61", "#D53E4F")
} else if (pal_mode == "crimson" || pal_mode == "marker_crimson") {
  c("#EBEBEB", "#E4B2B2", "#C75656", "#9B1D2C")
} else {
  # Default sfig03_A teal-navy high-contrast ramp
  c("#EDF5EE", "#B5DDC7", "#6FB1BA", "#3B70A2", "#1E3668")
}

n_cells_per <- nrow(df) / max(1L, n_f)
pt_sz <- as.numeric(st$dot_size)
if (n_cells_per > 4000) pt_sz <- min(pt_sz, 0.55)
fs <- as.numeric(st$font_size)
wq <- as.numeric(st$winsor_q)

panels <- lapply(feats, function(fn) {
  d <- df[df$feature == fn, , drop = FALSE]
  d <- d[order(d$value), , drop = FALSE]
  if (wq < 1.0 && wq > 0.5) {
    lo <- as.numeric(stats::quantile(d$value, 1 - wq, na.rm = TRUE))
    hi <- as.numeric(stats::quantile(d$value, wq, na.rm = TRUE))
  } else {
    lo <- min(d$value, na.rm = TRUE)
    hi <- max(d$value, na.rm = TRUE)
  }
  if (!is.finite(lo) || !is.finite(hi) || abs(hi - lo) < 1e-9) {
    lo <- lo - 0.5
    hi <- hi + 0.5
  }
  # Strictly 3-4 crisp pretty ticks inside [lo, hi] so independent colorbars NEVER crowd!
  brks <- scales::pretty_breaks(n = 4)(c(lo, hi))
  brks <- brks[brks >= lo - 1e-9 & brks <= hi + 1e-9]
  if (length(brks) < 2L) brks <- c(lo, (lo + hi) / 2, hi)
  if (length(brks) > 4L) brks <- brks[round(seq(1, length(brks), length.out = 4L))]

  ggplot2::ggplot(d, ggplot2::aes(x = umap_1, y = umap_2, colour = value)) +
    ggplot2::geom_point(size = pt_sz, alpha = 0.94, shape = 16, stroke = 0) +
    ggplot2::scale_colour_gradientn(
      colors = pal_cols,
      limits = c(lo, hi),
      breaks = brks,
      labels = scales::label_number(accuracy = if ((hi - lo) < 1.2) 0.1 else if ((hi - lo) < 8) 0.5 else 1),
      oob    = scales::squish,
      name   = NULL
    ) +
    ggplot2::labs(title = fn, x = "UMAP_1", y = "UMAP_2") +
    ggplot2::guides(colour = ggplot2::guide_colorbar(
      barwidth = grid::unit(0.28, "cm"),
      barheight = grid::unit(2.05, "cm"),
      frame.colour = "#111111",
      frame.linewidth = 0.40,
      ticks.colour = "#111111"
    )) +
    ggplot2::theme_classic(base_size = fs, base_family = "sans") +
    ggplot2::theme(
      plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line        = ggplot2::element_line(colour = "#111111", linewidth = 0.78),
      axis.text        = ggplot2::element_blank(),
      axis.ticks       = ggplot2::element_blank(),
      plot.title       = ggplot2::element_text(size = fs * 1.18, face = "bold", colour = "#111111", hjust = 0.5, margin = ggplot2::margin(b = 3)),
      axis.title.x     = ggplot2::element_text(size = fs * 0.90, colour = "#111111", margin = ggplot2::margin(t = 3)),
      axis.title.y     = ggplot2::element_text(size = fs * 0.90, colour = "#111111", margin = ggplot2::margin(r = 3)),
      legend.position  = "right",
      legend.text      = ggplot2::element_text(size = fs * 0.80, colour = "#111111"),
      legend.margin    = ggplot2::margin(0, 3, 0, -2),
      plot.margin      = ggplot2::margin(6, 5, 6, 8)
    )
})

ncol_in <- as.integer(st$ncol)
ncol_use <- if (ncol_in > 0L) min(ncol_in, n_f) else if (n_f <= 4L) n_f else if (n_f <= 6L) 3L else 4L
nrow_use <- ceiling(n_f / ncol_use)
n_slots <- ncol_use * nrow_use
if (n_f < n_slots) {
  for (k in seq_len(n_slots - n_f)) panels[[length(panels) + 1L]] <- patchwork::plot_spacer()
}

p_all <- patchwork::wrap_plots(panels, ncol = ncol_use, nrow = nrow_use) +
  patchwork::plot_annotation(
    title = if (nzchar(st$title)) st$title else NULL,
    theme = ggplot2::theme(
      plot.background = ggplot2::element_rect(fill = "white", colour = NA),
      plot.title      = ggplot2::element_text(size = fs * 1.24, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 5))
    )
  ) &
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

w_use <- max(as.numeric(st$width_in), ncol_use * 2.60)
h_use <- max(as.numeric(st$height_in), nrow_use * 2.55 + (if (nzchar(st$title)) 0.45 else 0.10))
save_ggplot_all(p_all, cli$out, w_use, h_use, as.integer(st$dpi))
