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
  library(patchwork)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 7.4, height = 4.3, dpi = 300,
  effect_label = "OR",
  forest_title = "",
  null_value = 1.0,
  x_cap = 0,
  sig_color = "#BC3C29",
  ns_color = "#0072B5",
  font_size = 12.2
))

df <- utils::read.csv(file.path(cli$data, "subgroup-effect-table.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("label", "estimate", "lower", "upper") %in% colnames(df)))
df <- df[is.finite(df$estimate) & is.finite(df$lower) & is.finite(df$upper), , drop = FALSE]
stopifnot(nrow(df) >= 1L)

parse_p_num <- function(x) {
  if (is.numeric(x)) return(x)
  s <- trimws(as.character(x))
  out <- suppressWarnings(as.numeric(s))
  lt <- grepl("^<", s)
  out[lt] <- suppressWarnings(as.numeric(sub("^<\\s*", "", s[lt]))) * 0.5
  out
}

p_raw <- if ("p" %in% colnames(df)) df$p else rep(NA, nrow(df))
p_num <- parse_p_num(p_raw)
p_txt <- if (is.numeric(p_raw)) {
  vapply(p_raw, fmt_p_short, character(1))
} else {
  ifelse(is.na(p_raw) | !nzchar(trimws(as.character(p_raw))), "NA", trimws(as.character(p_raw)))
}

eff_lbl <- as.character(st$effect_label)
null_v <- as.numeric(st$null_value)
f_title <- if (nzchar(st$forest_title)) {
  as.character(st$forest_title)
} else if (toupper(eff_lbl) == "HR") {
  "Hazard Ratio"
} else if (toupper(eff_lbl) == "OR") {
  "Odds Ratio"
} else {
  eff_lbl
}

# Smart truncation cap: honor explicit style$x_cap (>0), else cap extreme outlier upper CI cleanly
max_hi <- max(df$upper, na.rm = TRUE)
max_est <- max(df$estimate, na.rm = TRUE)
x_cap_in <- as.numeric(st$x_cap)
if (is.finite(x_cap_in) && x_cap_in > 0) {
  x_cap <- x_cap_in
} else if (max_hi > max(25, 3.2 * max_est)) {
  x_cap <- max(10, ceiling(max_est * 2.2 / 5) * 5)
  x_cap <- min(x_cap, 25)
} else {
  x_cap <- max_hi * 1.06
}
x_cap <- max(x_cap, null_v * 2.0)

en_dash <- intToUtf8(0x2013L)
n_rows <- nrow(df)
df$y_num     <- rev(seq_len(n_rows))
df$sig       <- ifelse(is.finite(p_num), p_num < 0.05, (df$lower > null_v | df$upper < null_v))
df$face_txt  <- ifelse(df$sig, "bold", "plain")
df$p_txt     <- p_txt
df$eff_txt   <- sprintf("%.2f (%.2f%s%.2f)", df$estimate, df$lower, en_dash, df$upper)
df$hi_plot   <- pmin(df$upper, x_cap)
df$est_plot  <- pmin(df$estimate, x_cap)
df$trunc_hi  <- df$upper > x_cap
df$lo_plot   <- pmax(df$lower, 0)

y_lims <- c(0.35, n_rows + 1.50)
fs <- as.numeric(st$font_size)
fs_row <- if (n_rows > 12L) fs * 0.85 else fs
fs_hdr <- fs_row * 1.06

# Scale horizontal column anchors cleanly for covariate label width (handles 35+ char clinical labels!)
max_lbl_ch <- max(nchar(df$label), 12L)
x_p   <- max(2.05, 0.45 + max_lbl_ch * 0.118)
x_ci  <- x_p + 1.32
x_end <- x_ci + 0.96

p_tbl <- ggplot2::ggplot(df, ggplot2::aes(y = y_num)) +
  ggplot2::geom_text(ggplot2::aes(x = 0.00, label = label, fontface = face_txt), hjust = 0,
                     size = pt2mm(fs_row), colour = "#111111") +
  ggplot2::geom_text(ggplot2::aes(x = x_p, label = p_txt, fontface = face_txt), hjust = 0.5,
                     size = pt2mm(fs_row), colour = "#111111") +
  ggplot2::geom_text(ggplot2::aes(x = x_ci, label = eff_txt, fontface = face_txt), hjust = 0.5,
                     size = pt2mm(fs_row * 0.94), colour = "#111111") +
  ggplot2::annotate("text", x = x_p, y = n_rows + 1.00, label = 'bold(italic("P") * " value")',
                    parse = TRUE, size = pt2mm(fs_hdr), hjust = 0.5, colour = "#111111") +
  ggplot2::annotate("text", x = x_ci, y = n_rows + 1.00, label = sprintf("%s (95%% CI)", eff_lbl),
                    fontface = "bold", size = pt2mm(fs_hdr), hjust = 0.5, colour = "#111111") +
  ggplot2::annotate("segment", x = 0.0, xend = x_end, y = n_rows + 0.50, yend = n_rows + 0.50,
                    linewidth = 1.05, colour = "#111111") +
  ggplot2::scale_x_continuous(limits = c(0, x_end + 0.05), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = y_lims, expand = c(0, 0)) +
  ggplot2::coord_cartesian(clip = "off") +
  ggplot2::theme_void(base_size = fs_row, base_family = "sans") +
  ggplot2::theme(
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin     = ggplot2::margin(12, 2, 22, 8)
  )

x_brk <- pretty(c(0, x_cap), n = 4)
x_brk <- x_brk[x_brk >= 0 & x_brk <= x_cap * 1.05]
x_arrow_end <- x_cap * 1.03

p_for <- ggplot2::ggplot(df, ggplot2::aes(y = y_num)) +
  ggplot2::annotate("segment", x = null_v, xend = null_v, y = 0.35, yend = n_rows + 0.50,
                    linetype = "dashed", colour = "#444444", linewidth = 0.85) +
  ggplot2::geom_segment(
    data = dplyr::filter(df, !trunc_hi),
    ggplot2::aes(x = lo_plot, xend = hi_plot, y = y_num, yend = y_num),
    linewidth = 1.05, colour = "#111111"
  ) +
  ggplot2::geom_segment(
    data = dplyr::filter(df, trunc_hi),
    ggplot2::aes(x = lo_plot, xend = x_arrow_end, y = y_num, yend = y_num),
    linewidth = 1.15, colour = "#111111",
    arrow = grid::arrow(length = grid::unit(0.24, "cm"), type = "closed")
  ) +
  ggplot2::geom_point(ggplot2::aes(x = est_plot, y = y_num, colour = sig), size = 3.8) +
  ggplot2::annotate("text", x = x_cap * 0.50, y = n_rows + 1.00, label = f_title,
                    fontface = "bold", size = pt2mm(if (nchar(f_title) > 22L) fs_hdr * 0.90 else fs_hdr),
                    hjust = 0.5, colour = "#111111") +
  ggplot2::annotate("segment", x = 0, xend = x_arrow_end * 1.02, y = n_rows + 0.50, yend = n_rows + 0.50,
                    linewidth = 1.05, colour = "#111111") +
  ggplot2::scale_colour_manual(values = c("TRUE" = st$sig_color, "FALSE" = st$ns_color)) +
  ggplot2::scale_x_continuous(limits = c(-x_cap * 0.02, x_arrow_end * 1.06), breaks = x_brk, expand = c(0.01, 0)) +
  ggplot2::scale_y_continuous(limits = y_lims, expand = c(0, 0)) +
  ggplot2::coord_cartesian(clip = "off") +
  ggplot2::labs(x = NULL, y = NULL) +
  ggplot2::theme_classic(base_size = fs_row, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    legend.position   = "none",
    axis.line.y       = ggplot2::element_blank(),
    axis.ticks.y      = ggplot2::element_blank(),
    axis.text.y       = ggplot2::element_blank(),
    axis.line.x       = ggplot2::element_line(colour = "#111111", linewidth = 0.95),
    axis.ticks.x      = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length = grid::unit(3.8, "pt"),
    axis.text.x       = ggplot2::element_text(size = fs_row * 0.92, colour = "#111111", margin = ggplot2::margin(t = 3)),
    plot.margin       = ggplot2::margin(12, 14, 4, 8)
  )

tbl_ratio <- max(1.68, x_end / 2.40)
p_all <- (p_tbl | p_for) + patchwork::plot_layout(widths = c(tbl_ratio, 1.00))
w_use <- max(as.numeric(st$width), 6.2 + max_lbl_ch * 0.095)
h_use <- max(as.numeric(st$height), 1.6 + n_rows * 0.28)
save_ggplot_all(p_all, cli$out, w_use, h_use, as.integer(st$dpi))
