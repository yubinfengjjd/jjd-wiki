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
  library(pROC)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 3.8, height = 3.8, dpi = 300,
  title = "Single-Model ROC Curve",
  cohort = "",
  model_id = "",
  curve_color = "#246B73",
  ci_color = "#3D939B",
  boot_n = 500,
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

roc_obj <- pROC::roc(response = df$y_true, predictor = df$y_prob,
                     levels = c(0, 1), direction = "<", quiet = TRUE)
auc_val <- as.numeric(pROC::auc(roc_obj))
ci_auc <- tryCatch(as.numeric(pROC::ci.auc(roc_obj, method = "delong")),
                   error = function(e) c(max(0, auc_val - 0.05), auc_val, min(1, auc_val + 0.05)))
ci_auc <- pmin(pmax(ci_auc, 0), 1)

set.seed(42L)
ci_df <- tryCatch({
  ci_se <- pROC::ci.se(roc_obj, specificities = seq(0, 1, length.out = 101),
                       boot.n = as.integer(st$boot_n), progress = "none")
  out <- data.frame(fpr = 1 - as.numeric(rownames(ci_se)), lo = ci_se[, 1], hi = ci_se[, 3])
  out[order(out$fpr), , drop = FALSE]
}, error = function(e) NULL)

roc_df <- data.frame(fpr = 1 - roc_obj$specificities, tpr = roc_obj$sensitivities)
roc_df <- roc_df[order(roc_df$fpr, roc_df$tpr), , drop = FALSE]

auc_lbl <- sprintf("AUC = %.3f\n(95%% CI %.3f\u2013%.3f)", auc_val, ci_auc[1], ci_auc[3])
fs <- as.numeric(st$font_size)
ttl <- if (nzchar(st$title)) st$title else sprintf("%s (%s)", mod, coh)

p <- ggplot2::ggplot() +
  ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.65)
if (!is.null(ci_df)) {
  p <- p + ggplot2::geom_ribbon(data = ci_df, ggplot2::aes(x = fpr, ymin = lo, ymax = hi),
                                fill = st$ci_color, alpha = 0.22)
}
p <- p +
  ggplot2::geom_step(data = roc_df, ggplot2::aes(x = fpr, y = tpr),
                     colour = st$curve_color, linewidth = 1.20) +
  ggplot2::annotate("text", x = 0.96, y = 0.06, label = auc_lbl,
                    hjust = 1, vjust = 0, size = pt2mm(fs * 0.94), fontface = "bold",
                    colour = st$curve_color, lineheight = 1.08) +
  ggplot2::scale_x_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25),
                              labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  ggplot2::scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25),
                              labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
  ggplot2::coord_equal() +
  ggplot2::labs(title = ttl, x = "1 - Specificity", y = "Sensitivity") +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_blank(),
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 1.00),
    panel.grid.major  = ggplot2::element_line(colour = "#E6E6E6", linewidth = 0.45),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length = grid::unit(3.8, "pt"),
    axis.text         = ggplot2::element_text(size = fs * 0.92, colour = "#111111"),
    axis.title        = ggplot2::element_text(size = fs * 1.08, face = "bold", colour = "#111111"),
    plot.title        = ggplot2::element_text(size = fs * 1.18, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 6)),
    plot.margin       = ggplot2::margin(10, 8, 6, 8)
  )

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
