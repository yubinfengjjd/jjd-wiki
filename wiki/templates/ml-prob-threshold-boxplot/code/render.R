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

save_base_all <- function(draw_fn, out_dir, width_in, height_in, dpi = 300L) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  grDevices::png(file.path(out_dir, "figure.png"), width = width_in, height = height_in, units = "in", res = dpi, bg = "white")
  draw_fn()
  grDevices::dev.off()
  grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = width_in, height = height_in, bg = "white")
  draw_fn()
  grDevices::dev.off()
  grDevices::svg(file.path(out_dir, "figure.svg"), width = width_in, height = height_in, bg = "white")
  draw_fn()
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

recycle_pal <- function(pal, n) {
  if (length(pal) >= n) return(pal[seq_len(n)])
  grDevices::colorRampPalette(pal)(n)
}

suppressPackageStartupMessages({
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 3.2, height = 3.6, dpi = 300,
  title = "Predicted Probability",
  cohort = "",
  model_id = "",
  neg_label = "pN0",
  pos_label = "pN1",
  palette = c("#4A81B0", "#D86843"),
  font_size = 10.6
))

df <- utils::read.csv(file.path(cli$data, "binary-ml-predictions.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cohort", "model_id", "y_true", "y_prob") %in% colnames(df)))
df <- df[is.finite(df$y_true) & is.finite(df$y_prob), , drop = FALSE]
coh <- if (nzchar(st$cohort) && st$cohort %in% df$cohort) st$cohort else df$cohort[1]
df <- df[df$cohort == coh, , drop = FALSE]
mod <- if (nzchar(st$model_id) && st$model_id %in% df$model_id) st$model_id else df$model_id[1]
df <- df[df$model_id == mod, , drop = FALSE]
df$y_true <- as.integer(df$y_true > 0)
stopifnot(nrow(df) >= 4L, length(unique(df$y_true)) == 2L)

neg_l <- as.character(st$neg_label)
pos_l <- as.character(st$pos_label)
df$cls <- factor(ifelse(df$y_true == 1L, pos_l, neg_l), levels = c(neg_l, pos_l))

thr <- if ("threshold" %in% colnames(df) && any(is.finite(df$threshold))) {
  df$threshold[which(is.finite(df$threshold))[1]]
} else {
  0.5
}

wp <- suppressWarnings(stats::wilcox.test(y_prob ~ cls, data = df)$p.value)
yr <- range(c(df$y_prob, thr), na.rm = TRUE)
y_span <- max(0.22, diff(yr))
y_br   <- yr[2] + 0.08 * y_span
y_top  <- yr[2] + 0.25 * y_span
y_bot  <- max(0.0, yr[1] - 0.05 * y_span)
pt_sz  <- if (nrow(df) < 50L) 2.10 else if (nrow(df) < 180L) 1.65 else 1.35
pal    <- stats::setNames(recycle_pal(unlist(st$palette), 2L), c(neg_l, pos_l))
fs     <- as.numeric(st$font_size)
max_ch <- max(nchar(c(neg_l, pos_l)), 4L)

set.seed(42L)
p <- ggplot2::ggplot(df, ggplot2::aes(x = cls, y = y_prob, color = cls)) +
  ggplot2::geom_hline(yintercept = thr, linetype = "dashed", colour = "#333333", linewidth = 0.65) +
  ggplot2::geom_boxplot(width = 0.48, outlier.shape = NA, fill = NA, linewidth = 0.95) +
  ggplot2::geom_jitter(width = 0.17, height = 0, size = pt_sz, alpha = 0.76, shape = 16, stroke = 0) +
  ggplot2::annotate("segment", x = 1, xend = 2, y = y_br, yend = y_br, colour = "#111111", linewidth = 0.85) +
  ggplot2::annotate("segment", x = 1, xend = 1, y = y_br - 0.025 * y_span, yend = y_br, colour = "#111111", linewidth = 0.85) +
  ggplot2::annotate("segment", x = 2, xend = 2, y = y_br - 0.025 * y_span, yend = y_br, colour = "#111111", linewidth = 0.85) +
  ggplot2::annotate("text", x = 1.5, y = y_br + 0.03 * y_span, label = fmt_p_expr(wp),
                    parse = TRUE, size = pt2mm(fs * 0.96), vjust = 0, colour = "#111111") +
  ggplot2::scale_color_manual(values = pal) +
  ggplot2::scale_y_continuous(limits = c(y_bot, y_top), expand = c(0.01, 0)) +
  ggplot2::labs(title = st$title, x = NULL, y = "Probability") +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.95),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length = grid::unit(3.8, "pt"),
    legend.position   = "none",
    axis.text.x       = ggplot2::element_text(angle = 36, hjust = 1, vjust = 1, size = fs * 1.02, face = "italic", colour = "#111111"),
    axis.text.y       = ggplot2::element_text(size = fs * 0.94, colour = "#111111"),
    axis.title.y      = ggplot2::element_text(size = fs * 1.10, face = "bold", colour = "#111111", margin = ggplot2::margin(r = 3)),
    plot.title        = ggplot2::element_text(size = fs * 1.16, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 5)),
    plot.margin       = ggplot2::margin(10, 8, 4, max(8, round(max_ch * 1.25)))
  )

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
