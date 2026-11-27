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
  width = 6.6, height = 3.5, dpi = 300,
  title = "",
  cohort = "",
  palette = c("#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2"),
  show_legend = TRUE,
  font_size = 10.2
))

df <- utils::read.csv(file.path(cli$data, "binary-ml-predictions.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cohort", "model_id") %in% colnames(df)))
coh <- if (nzchar(st$cohort) && st$cohort %in% df$cohort) st$cohort else df$cohort[1]
df <- df[df$cohort == coh, , drop = FALSE]

has_thr <- "curve_type" %in% colnames(df) && any(tolower(as.character(df$curve_type)) == "threshold", na.rm = TRUE)
if (has_thr) {
  sub <- df[tolower(as.character(df$curve_type)) == "threshold" & is.finite(df$x_val) & is.finite(df$y_val), , drop = FALSE]
  m_raw <- tolower(trimws(as.character(sub$metric_name)))
  map_lbl <- c(sens = "Sensitivity", sensitivity = "Sensitivity",
               spec = "Specificity", specificity = "Specificity",
               ppv = "PPV", npv = "NPV")
  sub$metric_lbl <- unname(map_lbl[m_raw])
  sub <- sub[!is.na(sub$metric_lbl), , drop = FALSE]
  y_scale <- if (max(sub$y_val, na.rm = TRUE) <= 1.05) 100 else 1
  thr_df <- data.frame(
    model_id   = as.character(sub$model_id),
    threshold  = as.numeric(sub$x_val),
    perf_pct   = as.numeric(sub$y_val) * y_scale,
    metric_lbl = factor(sub$metric_lbl, levels = c("Sensitivity", "Specificity", "PPV", "NPV")),
    stringsAsFactors = FALSE
  )
} else {
  stopifnot(all(c("y_true", "y_prob") %in% colnames(df)))
  mods0 <- unique(as.character(df$model_id))
  tgrid <- seq(0.02, 0.98, by = 0.02)
  thr_df <- dplyr::bind_rows(lapply(mods0, function(m) {
    dm <- df[df$model_id == m & is.finite(df$y_true) & is.finite(df$y_prob), , drop = FALSE]
    yt <- as.integer(dm$y_true > 0)
    dplyr::bind_rows(lapply(tgrid, function(th) {
      pr <- as.integer(dm$y_prob >= th)
      tp <- sum(pr == 1 & yt == 1); fp <- sum(pr == 1 & yt == 0)
      tn <- sum(pr == 0 & yt == 0); fn <- sum(pr == 0 & yt == 1)
      data.frame(
        model_id = m, threshold = th,
        metric_lbl = factor(c("Sensitivity", "Specificity", "PPV", "NPV"), levels = c("Sensitivity", "Specificity", "PPV", "NPV")),
        perf_pct = 100 * c(if (tp + fn > 0) tp / (tp + fn) else NA_real_,
                           if (tn + fp > 0) tn / (tn + fp) else NA_real_,
                           if (tp + fp > 0) tp / (tp + fp) else NA_real_,
                           if (tn + fn > 0) tn / (tn + fn) else NA_real_),
        stringsAsFactors = FALSE
      )
    }))
  }))
  thr_df <- thr_df[is.finite(thr_df$perf_pct), , drop = FALSE]
}

mods <- unique(thr_df$model_id)
thr_df$model_id <- factor(thr_df$model_id, levels = mods)
pal <- stats::setNames(recycle_pal(unlist(st$palette), length(mods)), mods)
short_lbl <- function(s) {
  s <- gsub("Stepglm\\[backward\\]", "Step[bwd]", s)
  s <- gsub("Stepglm\\[both\\]", "Step[both]", s)
  s
}

fs <- as.numeric(st$font_size)
p <- ggplot2::ggplot(thr_df, ggplot2::aes(x = perf_pct, y = threshold, color = model_id)) +
  ggplot2::geom_path(linewidth = 0.95) +
  ggplot2::facet_wrap(~metric_lbl, nrow = 1) +
  ggplot2::scale_color_manual(values = pal, labels = short_lbl, name = NULL) +
  ggplot2::scale_x_reverse(limits = c(100, 0), breaks = c(100, 75, 50, 25, 0), expand = c(0.06, 0.06)) +
  ggplot2::scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  ggplot2::labs(title = if (nzchar(st$title)) st$title else NULL, x = "Performance (%)", y = "Threshold") +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_blank(),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.95),
    panel.grid.major  = ggplot2::element_line(colour = "#E6E6E6", linewidth = 0.45),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.78),
    axis.ticks.length = grid::unit(3.6, "pt"),
    strip.background  = ggplot2::element_rect(fill = "white", colour = "#111111", linewidth = 0.90),
    strip.text        = ggplot2::element_text(size = fs * 1.08, face = "bold.italic", colour = "#111111", margin = ggplot2::margin(t = 3.5, b = 3.5)),
    panel.spacing     = grid::unit(10.5, "pt"),
    axis.text.x       = ggplot2::element_text(size = fs * 0.74, colour = "#111111"),
    axis.text.y       = ggplot2::element_text(size = fs * 0.92, colour = "#111111"),
    axis.title        = ggplot2::element_text(size = fs * 1.10, face = "bold", colour = "#111111"),
    plot.title        = ggplot2::element_text(size = fs * 1.18, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 5)),
    legend.position   = if (isTRUE(st$show_legend)) "bottom" else "none",
    legend.text       = ggplot2::element_text(size = fs * 0.80, face = "bold", colour = "#111111"),
    legend.key.width  = grid::unit(14, "pt"),
    legend.margin     = ggplot2::margin(t = 0, b = 2),
    plot.margin       = ggplot2::margin(10, 8, 4, 8)
  ) +
  ggplot2::guides(color = ggplot2::guide_legend(nrow = if (length(mods) > 4L) 2L else 1L))

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
