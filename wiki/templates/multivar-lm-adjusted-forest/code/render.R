#!/usr/bin/env Rscript
# ==============================================================================
# Template: multivar-lm-adjusted-forest (Iron Law 7 Gold · Pure Canvas)
# Interface: linear-regression-forest-table (label, beta, lower, upper, p_value, fdr)
# Dedicated continuous additive-scale Beta (null=0) multivariable regression forest plot
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(readr)
  library(jsonlite)
  library(scales)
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

csv_path <- file.path(data_dir, "linear-regression-forest-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
req_cols <- c("label", "beta", "lower", "upper", "p_value", "fdr")
if (!all(req_cols %in% colnames(df))) {
  stop("Missing required columns in linear-regression-forest-table.csv: ", paste(setdiff(req_cols, colnames(df)), collapse = ", "))
}
if (nrow(df) == 0L) stop("Input linear-regression-forest-table.csv has 0 rows.")

df$label   <- as.character(df$label)
df$beta    <- as.numeric(df$beta)
df$lower   <- as.numeric(df$lower)
df$upper   <- as.numeric(df$upper)
df$p_value <- as.numeric(df$p_value)
df$fdr     <- as.numeric(df$fdr)

if (any(!is.finite(df$beta) | !is.finite(df$lower) | !is.finite(df$upper))) {
  stop("Non-finite beta/lower/upper detected in linear-regression-forest-table.csv.")
}
if (any(df$lower > df$beta + 1e-9 | df$upper < df$beta - 1e-9)) {
  stop("CI ordering violation: must satisfy lower <= beta <= upper.")
}
if (any(duplicated(df$label))) {
  stop("Duplicate row labels detected in linear-regression-forest-table.csv.")
}

null_v <- if ("null_value" %in% colnames(df) && is.finite(as.numeric(df$null_value[1]))) {
  as.numeric(df$null_value[1])
} else if (!is.null(style$null_value)) {
  as.numeric(style$null_value)
} else {
  0.0
}

nr <- nrow(df)
df$y_idx <- seq_len(nr)

fmt_num <- function(v) {
  if (!is.finite(v)) return("NA")
  if (v < 0.001) gsub("e\\-0", "e\u2212", sprintf("%.2e", v))
  else if (v < 0.01) sprintf("%.4f", v)
  else sprintf("%.3f", v)
}
df$lbl_txt <- vapply(seq_len(nr), function(i) {
  sprintf("P = %s, FDR = %s", fmt_num(df$p_value[i]), fmt_num(df$fdr[i]))
}, character(1))

fdr_cut  <- if (!is.null(style$fdr_cutoff)) as.numeric(style$fdr_cutoff) else 0.05
sig_col  <- if (!is.null(style$sig_color)) as.character(style$sig_color) else "#B83227"
ns_col   <- if (!is.null(style$ns_color)) as.character(style$ns_color) else "#111111"
pt_sz    <- if (!is.null(style$point_size)) as.numeric(style$point_size) else 3.0
font_fam <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
x_lab    <- if (!is.null(style$xlab)) as.character(style$xlab) else "Adjusted effect size (Beta, 95% CI)"
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

df$pt_col <- ifelse(is.finite(df$fdr) & df$fdr < fdr_cut, sig_col, ns_col)

x_min_raw <- min(df$lower, null_v, na.rm = TRUE)
x_max_raw <- max(df$upper, null_v, na.rm = TRUE)
x_span <- max(x_max_raw - x_min_raw, 1.0)
x_lo <- x_min_raw - x_span * 0.08
x_hi <- x_max_raw + x_span * 0.42
# Place P/FDR strictly to the right of upper CI whisker (guaranteed 0 overlap with dashed null line or errorbars!)
df$lbl_x <- x_max_raw + x_span * 0.05

max_ch <- max(nchar(df$label))
y_fs <- max(7.0, min(9.2, 9.2 - max(0, max_ch - 14) * 0.08))
fmt_minus <- function(x) gsub("-", "\u2212", format(round(x, 2), trim = TRUE, scientific = FALSE))

p <- ggplot2::ggplot(df, ggplot2::aes(x = beta, y = y_idx)) +
  ggplot2::geom_vline(xintercept = null_v, linetype = "dashed", colour = "#444444", linewidth = 0.65) +
  ggplot2::geom_errorbarh(ggplot2::aes(xmin = lower, xmax = upper, colour = I(pt_col)), height = 0.18, linewidth = 0.68) +
  ggplot2::geom_point(ggplot2::aes(colour = I(pt_col)), size = pt_sz, shape = 16) +
  ggplot2::geom_text(
    ggplot2::aes(x = lbl_x, y = y_idx, label = lbl_txt),
    family = font_fam, fontface = "bold", size = 2.75, colour = "#111111", hjust = 0
  ) +
  ggplot2::scale_y_continuous(
    breaks = seq_len(nr),
    labels = df$label,
    limits = c(0.45, nr + 0.60),
    expand = c(0, 0)
  ) +
  ggplot2::scale_x_continuous(
    limits = c(x_lo, x_hi),
    breaks = scales::pretty_breaks(n = 5),
    labels = fmt_minus
  ) +
  ggplot2::labs(title = title_txt, x = x_lab, y = NULL) +
  ggplot2::theme_classic(base_size = 9.0, base_family = font_fam) +
  ggplot2::theme(
    plot.title = ggplot2::element_text(size = 10.0, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 6)),
    axis.text.y = ggplot2::element_text(size = y_fs, face = "bold", colour = "#111111"),
    axis.text.x = ggplot2::element_text(size = 8.4, face = "bold", colour = "#111111"),
    axis.title.x = ggplot2::element_text(size = 9.2, face = "bold", colour = "#111111", margin = ggplot2::margin(t = 5)),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin = ggplot2::margin(8, 12, 8, 8)
  )

w_in <- if (!is.null(style$width_in)) max(as.numeric(style$width_in), 5.6 + max_ch * 0.06) else max(6.4, 5.6 + max_ch * 0.06)
h_in <- if (!is.null(style$height_in)) max(as.numeric(style$height_in), 1.6 + nr * 0.45) else max(3.2, 1.6 + nr * 0.45)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
