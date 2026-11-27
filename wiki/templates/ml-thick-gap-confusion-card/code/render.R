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
  library(cowplot)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 3.8, height = 3.4, dpi = 300,
  cohort = "",
  model_id = "",
  neg_label = "pN0",
  pos_label = "pN1",
  pred_low_label = "Low",
  pred_high_label = "High",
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

thr <- if ("threshold" %in% colnames(df) && any(is.finite(df$threshold))) {
  df$threshold[which(is.finite(df$threshold))[1]]
} else {
  0.5
}
pred <- as.integer(df$y_prob >= thr)
yt   <- df$y_true

tn <- sum(yt == 0L & pred == 0L)
fp <- sum(yt == 0L & pred == 1L)
fn <- sum(yt == 1L & pred == 0L)
tp <- sum(yt == 1L & pred == 1L)
tot <- tn + fp + fn + tp
stopifnot(tot > 0L)

# Zero-division safe metrics (handles degenerate TN=0 / TP=0 / FP=0 / FN=0 cleanly!)
safe_div <- function(a, b) if (b > 0) a / b else NA_real_
sens <- safe_div(tp, tp + fn)
spec <- safe_div(tn, tn + fp)
prec <- safe_div(tp, tp + fp)
rec  <- sens
f1   <- if (is.finite(prec) && is.finite(rec) && (prec + rec) > 0) 2 * prec * rec / (prec + rec) else if ((tp + fp + fn) > 0) 0.0 else NA_real_
acc  <- safe_div(tp + tn, tot)
pe   <- ((tp + fp) * (tp + fn) + (fn + tn) * (fp + tn)) / (tot^2)
kap  <- if (abs(1 - pe) > 1e-12) (acc - pe) / (1 - pe) else 0.0

fmt_m <- function(v) {
  if (is.na(v) || !is.finite(v)) return("NA")
  gsub("-", "\u2212", sprintf("%.3f", v))
}

neg_l <- as.character(st$neg_label)
pos_l <- as.character(st$pos_label)
pl_l  <- as.character(st$pred_low_label)
ph_l  <- as.character(st$pred_high_label)
pal4  <- c(TN = "#4D82B0", FN = "#3B93A3", FP = "#C69E7C", TP = "#D9914A")
fs    <- as.numeric(st$font_size)

cm_tiles <- data.frame(
  Actual    = factor(c(neg_l, pos_l, neg_l, pos_l), levels = c(neg_l, pos_l)),
  Predicted = factor(c(pl_l, pl_l, ph_l, ph_l), levels = c(ph_l, pl_l)),
  cnt       = c(tn, fn, fp, tp),
  fill_col  = unname(pal4[c("TN", "FN", "FP", "TP")]),
  stringsAsFactors = FALSE
)

p_mat <- ggplot2::ggplot(cm_tiles, ggplot2::aes(x = Actual, y = Predicted, fill = I(fill_col))) +
  ggplot2::geom_tile(colour = "white", linewidth = 5.0) +
  ggplot2::geom_text(ggplot2::aes(label = cnt), colour = "white", fontface = "bold", size = 6.6) +
  ggplot2::scale_x_discrete(position = "top", expand = c(0, 0)) +
  ggplot2::scale_y_discrete(expand = c(0, 0)) +
  ggplot2::coord_fixed(ratio = 0.76) +
  ggplot2::labs(title = "Actual", x = NULL, y = "Predicted") +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line       = ggplot2::element_blank(),
    axis.ticks      = ggplot2::element_blank(),
    plot.title      = ggplot2::element_text(size = fs * 1.18, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 2)),
    axis.text.x.top = ggplot2::element_text(size = fs * 1.04, face = "bold", colour = "#111111", margin = ggplot2::margin(b = 2)),
    axis.text.y     = ggplot2::element_text(size = fs * 1.04, face = "bold", colour = "#111111", angle = 90, hjust = 0.5, margin = ggplot2::margin(r = 2)),
    axis.title.y    = ggplot2::element_text(size = fs * 1.16, face = "bold", colour = "#111111", margin = ggplot2::margin(r = 2)),
    plot.margin     = ggplot2::margin(10, 8, 2, 8)
  )

r1_lbl <- c("Sensitivity", "Specificity", "Precision", "Recall")
r1_val <- vapply(c(sens, spec, prec, rec), fmt_m, character(1))
r1_x   <- c(0.135, 0.385, 0.635, 0.875)

r2_lbl <- c("F1score", "Accuracy", "Kappa")
r2_val <- vapply(c(f1, acc, kap), fmt_m, character(1))
r2_x   <- c(0.22, 0.50, 0.78)

df_card <- data.frame(
  x   = c(r1_x, r1_x, r2_x, r2_x),
  y   = c(rep(0.81, 4), rep(0.56, 4), rep(0.32, 3), rep(0.09, 3)),
  txt = c(r1_lbl, r1_val, r2_lbl, r2_val),
  ff  = c(rep("bold", 4), rep("plain", 4), rep("bold", 3), rep("plain", 3)),
  stringsAsFactors = FALSE
)

p_card <- ggplot2::ggplot() +
  ggplot2::geom_rect(ggplot2::aes(xmin = 0.01, xmax = 0.99, ymin = 0.01, ymax = 0.97),
                     fill = "white", colour = "#111111", linewidth = 1.00) +
  ggplot2::geom_text(data = df_card, ggplot2::aes(x = x, y = y, label = txt, fontface = ff),
                     size = pt2mm(fs * 0.86), colour = "#111111") +
  ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(0, 6, 4, 6))

p_all <- cowplot::plot_grid(p_mat, p_card, ncol = 1, rel_heights = c(0.64, 0.36)) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

save_ggplot_all(p_all, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
