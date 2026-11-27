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
  png_p <- file.path(out_dir, "figure.png")
  pdf_p <- file.path(out_dir, "figure.pdf")
  svg_p <- file.path(out_dir, "figure.svg")
  ggplot2::ggsave(png_p, plot = p, width = width_in, height = height_in, dpi = dpi, bg = "white")
  grDevices::cairo_pdf(pdf_p, width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
  grDevices::svg(svg_p, width = width_in, height = height_in, bg = "white")
  print(p)
  grDevices::dev.off()
}

pt2mm <- function(pt) pt / ggplot2::.pt

fmt_p_expr <- function(p) {
  if (is.na(p) || !is.finite(p)) return('italic("P") * " = NA"')
  if (p < 2.2e-16) return('italic("P") * " < 2.2e-16"')
  if (p < 0.001)   return(sprintf('italic("P") * " = %.1e"', p))
  if (p < 0.01)    return(sprintf('italic("P") * " = %.4f"', p))
  sprintf('italic("P") * " = %.3f"', p)
}

fmt_p_short <- function(p) {
  if (is.na(p) || !is.finite(p)) return("NA")
  if (p < 0.001) return("<0.001")
  if (p < 0.01)  return(sprintf("%.3f", p))
  sprintf("%.2f", p)
}

recycle_pal <- function(pal, n) {
  if (length(pal) >= n) return(pal[seq_len(n)])
  grDevices::colorRampPalette(pal)(n)
}

suppressPackageStartupMessages({
  library(scales)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 4.2, height = 4.4, dpi = 300,
  title = "Co-abundance Spearman Correlation",
  xlab = "",
  ylab = "",
  x_feature = "",
  y_feature = "",
  palette = c("#7093B6", "#48698A", "#A8CF87", "#D67A6E", "#8C6BB1", "#E69F00", "#56B4E9", "#009E73"),
  font_size = 11.0
))

raw <- utils::read.csv(file.path(cli$data, "render-grouped-values.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("celltype", "group", "value") %in% colnames(raw)))

# Build paired (x, y, grp) data.frame cleanly from either x_value column or 2-feature long format
if ("x_value" %in% colnames(raw)) {
  df <- data.frame(
    x = as.numeric(raw$x_value),
    y = as.numeric(raw$value),
    grp = as.character(raw$group),
    stringsAsFactors = FALSE
  )
  xlab_auto <- if (nzchar(st$xlab)) st$xlab else "Feature X"
  ylab_auto <- if (nzchar(st$ylab)) st$ylab else as.character(raw$celltype[1])
} else {
  feats <- unique(as.character(raw$celltype))
  stopifnot(length(feats) >= 2L)
  xf <- if (nzchar(st$x_feature) && st$x_feature %in% feats) st$x_feature else feats[1]
  yf <- if (nzchar(st$y_feature) && st$y_feature %in% feats) st$y_feature else feats[feats != xf][1]
  dx <- raw[raw$celltype == xf, , drop = FALSE]
  dy <- raw[raw$celltype == yf, , drop = FALSE]
  if ("sample_id" %in% colnames(raw)) {
    m <- merge(
      dx[, c("sample_id", "group", "value")],
      dy[, c("sample_id", "value")],
      by = "sample_id", suffixes = c("_x", "_y"), sort = FALSE
    )
    df <- data.frame(x = as.numeric(m$value_x), y = as.numeric(m$value_y), grp = as.character(m$group), stringsAsFactors = FALSE)
  } else {
    n_pair <- min(nrow(dx), nrow(dy))
    df <- data.frame(x = as.numeric(dx$value[seq_len(n_pair)]), y = as.numeric(dy$value[seq_len(n_pair)]), grp = as.character(dx$group[seq_len(n_pair)]), stringsAsFactors = FALSE)
  }
  xlab_auto <- if (nzchar(st$xlab)) st$xlab else xf
  ylab_auto <- if (nzchar(st$ylab)) st$ylab else yf
}

df <- df[is.finite(df$x) & is.finite(df$y) & !is.na(df$grp), , drop = FALSE]
lvls <- unique(df$grp)
df$grp_f <- factor(df$grp, levels = lvls)
n_grp <- length(lvls)
pal <- stats::setNames(recycle_pal(unlist(st$palette), n_grp), lvls)
shapes_pool <- c(16, 17, 15, 18, 1, 2, 0, 5)
shp <- stats::setNames(shapes_pool[((seq_len(n_grp) - 1L) %% length(shapes_pool)) + 1L], lvls)

ct <- suppressWarnings(stats::cor.test(df$x, df$y, method = "spearman", exact = FALSE))
rho <- as.numeric(ct$estimate)
pval <- as.numeric(ct$p.value)
n_obs <- nrow(df)

xr <- range(df$x, na.rm = TRUE)
yr <- range(df$y, na.rm = TRUE)
xs <- max(diff(xr), 1e-6)
ys <- max(diff(yr), 1e-6)

# Add generous sky headroom above top data points so 4-line Spearman block has ZERO point intersections
x_lim <- c(xr[1] - 0.05 * xs, xr[2] + 0.05 * xs)
y_lim <- c(yr[1] - 0.05 * ys, yr[2] + 0.28 * ys)
xl_span <- diff(x_lim)
yl_span <- diff(y_lim)

# Choose top-left for positive corr, top-right for negative corr; place legend in opposite open bottom corner
if (is.finite(rho) && rho < 0) {
  x_txt <- x_lim[2] - 0.03 * xl_span
  h_txt <- 1
  leg_pos <- c(0.03, 0.03)
  leg_just <- c(0, 0)
} else {
  x_txt <- x_lim[1] + 0.03 * xl_span
  h_txt <- 0
  leg_pos <- c(0.97, 0.03)
  leg_just <- c(1, 0)
}
# Extra check: if bottom corner has points near legend, add small bottom margin headroom
y_top <- y_lim[2] - 0.025 * yl_span
dy_txt <- 0.078 * yl_span
fs <- as.numeric(st$font_size)
pt_sz <- if (n_obs < 80L) 2.2 else if (n_obs < 400L) 1.7 else 1.45

p <- ggplot2::ggplot(df, ggplot2::aes(x = x, y = y)) +
  ggplot2::geom_point(ggplot2::aes(colour = grp_f, shape = grp_f), size = pt_sz, alpha = 0.72) +
  ggplot2::geom_smooth(method = "lm", formula = y ~ x, se = TRUE, colour = "#111111", fill = "#C8C8C8", linewidth = 1.25) +
  ggplot2::scale_colour_manual(values = pal, name = NULL) +
  ggplot2::scale_shape_manual(values = shp, name = NULL) +
  ggplot2::scale_x_continuous(limits = x_lim, expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = y_lim, expand = c(0, 0)) +
  ggplot2::annotate("text", x = x_txt, y = y_top, hjust = h_txt, vjust = 1,
                    size = pt2mm(fs * 0.96), colour = "#111111", label = "Spearman's") +
  ggplot2::annotate("text", x = x_txt, y = y_top - dy_txt, hjust = h_txt, vjust = 1,
                    size = pt2mm(fs * 0.96), colour = "#111111", parse = TRUE,
                    label = sprintf('italic("R") * " = %.2f"', rho)) +
  ggplot2::annotate("text", x = x_txt, y = y_top - 2 * dy_txt, hjust = h_txt, vjust = 1,
                    size = pt2mm(fs * 0.96), colour = "#111111", parse = TRUE,
                    label = fmt_p_expr(pval)) +
  ggplot2::annotate("text", x = x_txt, y = y_top - 3 * dy_txt, hjust = h_txt, vjust = 1,
                    size = pt2mm(fs * 0.96), colour = "#111111", parse = TRUE,
                    label = sprintf('italic("N") * " = %d"', n_obs)) +
  ggplot2::labs(title = st$title, x = xlab_auto, y = ylab_auto) +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background      = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background     = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line            = ggplot2::element_blank(),
    panel.border         = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 1.00),
    axis.ticks           = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length    = grid::unit(4.0, "pt"),
    axis.text            = ggplot2::element_text(size = fs * 0.94, colour = "#111111"),
    axis.title           = ggplot2::element_text(size = fs * 1.08, colour = "#111111"),
    plot.title           = ggplot2::element_text(size = fs * 1.22, face = "bold.italic", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 6)),
    legend.position      = leg_pos,
    legend.justification = leg_just,
    legend.key.size      = grid::unit(if (n_grp > 4L) 9 else 11, "pt"),
    legend.text          = ggplot2::element_text(size = if (n_grp > 4L) fs * 0.78 else fs * 0.88, colour = "#111111"),
    legend.background    = ggplot2::element_rect(fill = scales::alpha("white", 0.93), colour = "#222222", linewidth = 0.50),
    legend.margin        = ggplot2::margin(3, 5, 3, 4),
    plot.margin          = ggplot2::margin(10, 8, 6, 8)
  ) +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 2.4, alpha = 1)))

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
