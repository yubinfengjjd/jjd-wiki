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
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width_in = 8.4, height_in = 3.8, dpi = 300,
  title = "",
  condition_col = "condition",
  show_bg = TRUE,
  bg_color = "#E4E6EA",
  dot_size = 0.55,
  legend_position = "bottom",
  legend_cols = 0,
  ncol = 0,
  palette = c(
    "#4B89B9", "#E68A3E", "#44A07B", "#C84B4B", "#8C6BB1",
    "#D9B44A", "#3B93A3", "#D67A9E", "#6F99AD", "#20854E",
    "#B85C38", "#5C6BC0", "#7E6148", "#8491B4"
  ),
  font_size = 10.0
))

df <- utils::read.csv(file.path(cli$data, "render-umap-groups.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cell_id", "umap_1", "umap_2", "group") %in% colnames(df)))
df <- df[is.finite(df$umap_1) & is.finite(df$umap_2) & !is.na(df$group) & nzchar(trimws(as.character(df$group))), , drop = FALSE]
stopifnot(nrow(df) >= 3L)

ccol <- as.character(st$condition_col)
if (!(ccol %in% colnames(df))) {
  cand <- intersect(c("condition", "sample_id", "tissue_group", "batch", "stratum"), colnames(df))
  ccol <- if (length(cand) > 0L) cand[1] else ""
}
if (nzchar(ccol) && ccol %in% colnames(df)) {
  df$cond_raw <- as.character(df[[ccol]])
} else {
  df$cond_raw <- "All Cells"
}

cond_lvls <- unique(df$cond_raw)
n_cond <- length(cond_lvls)
# Wrap long condition titles cleanly (<= 24 chars/line) so 5-facet headers NEVER clip!
wrap_str <- function(s, w = 24L) {
  vapply(s, function(x) paste(strwrap(gsub("_", " ", x), width = w), collapse = "\n"), character(1))
}
cond_disp <- wrap_str(cond_lvls, w = if (n_cond >= 4L) 22L else 28L)
df$cond_f <- factor(df$cond_raw, levels = cond_lvls, labels = cond_disp)

grp_lvls <- unique(as.character(df$group))
df$group_f <- factor(as.character(df$group), levels = grp_lvls)
n_grp <- length(grp_lvls)
pal <- stats::setNames(recycle_pal(unlist(st$palette), n_grp), grp_lvls)

bg_df <- df[, c("umap_1", "umap_2"), drop = FALSE]
pt_sz <- as.numeric(st$dot_size)
if (nrow(df) > 8000L) pt_sz <- min(pt_sz, 0.30)
fs <- as.numeric(st$font_size)

ncol_in <- as.integer(st$ncol)
ncol_use <- if (ncol_in > 0L) ncol_in else if (n_cond <= 5L) n_cond else ceiling(n_cond / 2)
nrow_use <- ceiling(n_cond / ncol_use)

leg_pos <- as.character(st$legend_position)
leg_cols_in <- as.integer(st$legend_cols)
leg_cols <- if (leg_cols_in > 0L) leg_cols_in else if (leg_pos == "bottom") min(n_grp, if (max(nchar(grp_lvls)) > 14L) 4L else 6L) else 1L

p <- ggplot2::ggplot(df, ggplot2::aes(x = umap_1, y = umap_2, colour = group_f))
if (isTRUE(st$show_bg) && n_cond > 1L) {
  p <- p + ggplot2::geom_point(data = bg_df, ggplot2::aes(x = umap_1, y = umap_2),
                               inherit.aes = FALSE, colour = st$bg_color, size = pt_sz * 0.85, alpha = 0.60, shape = 16, stroke = 0)
}
p <- p +
  ggplot2::geom_point(size = pt_sz, alpha = 0.90, shape = 16, stroke = 0) +
  ggplot2::facet_wrap(~cond_f, ncol = ncol_use) +
  ggplot2::scale_colour_manual(values = pal, name = NULL) +
  ggplot2::labs(title = if (nzchar(st$title)) st$title else NULL, x = "UMAP_1", y = "UMAP_2") +
  ggplot2::guides(colour = ggplot2::guide_legend(ncol = leg_cols, override.aes = list(size = 3.2, alpha = 1))) +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.78),
    axis.ticks        = ggplot2::element_blank(),
    axis.text         = ggplot2::element_blank(),
    axis.title        = ggplot2::element_text(size = fs * 0.92, face = "bold", colour = "#111111"),
    strip.background  = ggplot2::element_rect(fill = "white", colour = "#111111", linewidth = 0.75),
    strip.text        = ggplot2::element_text(size = if (n_cond >= 5L) fs * 0.84 else fs * 0.96, face = "bold", colour = "#111111",
                                              lineheight = 1.02, margin = ggplot2::margin(t = 3.5, b = 3.5, l = 4, r = 4)),
    panel.spacing     = grid::unit(9, "pt"),
    legend.position   = leg_pos,
    legend.text       = ggplot2::element_text(size = fs * 0.88, colour = "#111111"),
    legend.key.height = grid::unit(12, "pt"),
    legend.key.width  = grid::unit(12, "pt"),
    legend.margin     = ggplot2::margin(t = 2, b = 2),
    plot.title        = ggplot2::element_text(size = fs * 1.15, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 5)),
    plot.margin       = ggplot2::margin(10, 10, 6, 10)
  )

max_title_lines <- max(vapply(strsplit(cond_disp, "\n", fixed = TRUE), length, integer(1)))
w_use <- max(as.numeric(st$width_in), ncol_use * 2.35 + (if (leg_pos == "right") 1.8 else 0.6))
h_use <- max(as.numeric(st$height_in), nrow_use * 2.65 + (max_title_lines - 1) * 0.25 + (if (leg_pos == "bottom") 0.85 else 0.35))
save_ggplot_all(p, cli$out, w_use, h_use, as.integer(st$dpi))
