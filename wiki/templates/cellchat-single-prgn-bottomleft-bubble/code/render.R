#!/usr/bin/env Rscript
# Template: cellchat-single-prgn-bottomleft-bubble (Iron Law 8B 4D Gold)
# Interface: cellchat-lr-table.csv (source, target, ligand, receptor, pathway_name, prob, pval)
# Features: single-cohort PRGn shape=21 stroke=0.55 bubble matrix, bottom-left 2-col vertical legends
# (leg_order="prob_left"|"cbar_left"), vector plotmath superscripts, & runtime data_size==legend_size (<1e-6) assert!

suppressPackageStartupMessages({
  library(ggplot2)
  library(cowplot)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
  library(grid)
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
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) style[[k]] <- ov[[k]]
}

csv_path <- file.path(data_dir, "cellchat-lr-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("source", "target", "ligand", "receptor", "prob", "pval") %in% colnames(df)))
df$prob <- as.numeric(df$prob)
df <- df[is.finite(df$prob) & df$prob > 0, , drop = FALSE]
stopifnot(nrow(df) >= 1L)

df$pair_y <- paste0(as.character(df$source), "->", as.character(df$target))
df$lr_x   <- paste0(as.character(df$ligand), "_", as.character(df$receptor))
y_lvls <- unique(df$pair_y)
x_lvls <- unique(df$lr_x)
df$pair_y <- factor(df$pair_y, levels = y_lvls)
df$lr_x   <- factor(df$lr_x, levels = x_lvls)

to_sup_expr <- function(nms) {
  out <- vector("list", length(nms))
  for (i in seq_along(nms)) {
    s <- gsub("\u207a", "+", nms[i], fixed = TRUE)
    if (grepl("\\+", s)) {
      parts <- strsplit(s, "\\+")[[1]]
      p1 <- gsub('"', "'", parts[1], fixed = TRUE)
      p2 <- if (length(parts) >= 2) gsub('"', "'", paste(parts[-1], collapse = "+"), fixed = TRUE) else ""
      txt <- if (nzchar(p2)) sprintf('"%s"^"+"*"%s"', p1, p2) else sprintf('"%s"^"+"', p1)
      out[[i]] <- parse(text = txt)[[1]]
    } else {
      out[[i]] <- parse(text = sprintf('"%s"', gsub('"', "'", s, fixed = TRUE)))[[1]]
    }
  }
  as.expression(out)
}

prng <- range(df$prob, na.rm = TRUE)
brks <- pretty(prng, n = 3)
brks <- brks[brks > 0 & brks >= prng[1] * 0.75 & brks <= prng[2] * 1.15]
if (length(brks) < 3L) brks <- round(seq(prng[1], prng[2], length.out = 3), 3)
if (length(brks) > 4L) brks <- brks[seq(1, length(brks), length.out = 3)]
lim_lo <- min(prng[1], min(brks))
lim_hi <- max(prng[2], max(brks))
if (lim_hi <= lim_lo) lim_hi <- lim_lo + 0.01

size_range <- c(1.8, 5.2)
pal_prgn_rev <- c("#1B7837", "#5AAE61", "#A6DBA0", "#F7F7F7", "#C2A5CF", "#9970AB", "#762A83")
leg_order <- if (!is.null(style$leg_order)) as.character(style$leg_order) else "prob_left"
stopifnot(leg_order %in% c("prob_left", "cbar_left"))

ny <- length(y_lvls); nx <- length(x_lvls)
max_y <- max(nchar(y_lvls)); max_x <- max(nchar(x_lvls))
y_fs <- max(6.2, min(8.2, 8.4 - max(0, max_y - 24) * 0.08))
x_fs <- max(6.2, min(8.0, 8.2 - max(0, max_x - 16) * 0.08))
leg_fs <- 7.2
fmt_bk <- if (lim_hi < 0.05) "%.3f" else "%.2f"

hi_rx <- if (!is.null(style$highlight_regex) && nzchar(as.character(style$highlight_regex))) as.character(style$highlight_regex) else ""
y_cols <- if (nzchar(hi_rx)) ifelse(grepl(hi_rx, y_lvls, ignore.case = TRUE), "#C62828", "#111111") else rep("#111111", ny)

bottom_pad <- max(26, 78 - max_x * 2.2)
p_main <- ggplot2::ggplot(df, ggplot2::aes(x = lr_x, y = pair_y)) +
  ggplot2::geom_point(ggplot2::aes(size = prob, fill = prob), shape = 21, colour = "#111111", stroke = 0.55) +
  ggplot2::scale_fill_gradientn(colours = pal_prgn_rev, limits = c(lim_lo, lim_hi), oob = scales::squish) +
  ggplot2::scale_size_continuous(range = size_range, limits = c(lim_lo, lim_hi)) +
  ggplot2::scale_y_discrete(labels = to_sup_expr(y_lvls)) +
  ggplot2::theme_bw(base_size = 9.0) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(colour = "#111111", fill = NA, linewidth = 0.65),
    panel.grid.major = ggplot2::element_line(colour = "#EAEAEA", linewidth = 0.35),
    panel.grid.minor = ggplot2::element_blank(),
    axis.title = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(angle = 90, hjust = 1, vjust = 0.5, size = x_fs, colour = "#111111"),
    axis.text.y = ggplot2::element_text(size = y_fs, colour = y_cols),
    axis.ticks = ggplot2::element_line(colour = "#111111", linewidth = 0.45),
    legend.position = "none",
    plot.margin = ggplot2::margin(6, 8, bottom_pad, 6)
  )

# Identical scale_size_continuous + shape=21 + stroke=0.55 for prob legend!
n_b <- length(brks)
df_sz <- data.frame(y = seq(n_b, 1, by = -1), prob_val = brks, lbl = sprintf(fmt_bk, brks), stringsAsFactors = FALSE)
p_prob <- ggplot2::ggplot(df_sz, ggplot2::aes(x = 0.55, y = y)) +
  ggplot2::geom_point(ggplot2::aes(size = prob_val), shape = 21, fill = "#111111", colour = "#111111", stroke = 0.55) +
  ggplot2::scale_size_continuous(range = size_range, limits = c(lim_lo, lim_hi), guide = "none") +
  ggplot2::geom_text(ggplot2::aes(x = 1.30, label = lbl), hjust = 0, size = (leg_fs - 0.5) / 2.845, colour = "#111111") +
  ggplot2::annotate("text", x = 0.15, y = n_b + 0.85, label = "prob", hjust = 0, vjust = 0, size = leg_fs / 2.845, colour = "#111111") +
  ggplot2::coord_cartesian(xlim = c(0.05, 3.2), ylim = c(0.35, n_b + 1.55), clip = "off") +
  ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(2, 2, 2, 2))

# Hard runtime assertion: exact data_size == legend_size (< 1e-6), identical shape=21 & stroke=0.55
gb_m <- ggplot2::ggplot_build(p_main)
gb_l <- ggplot2::ggplot_build(p_prob)
sz_m <- as.numeric(gb_m$plot$scales$get_scales("size")$map(brks))
sz_l <- as.numeric(gb_l$data[[1]]$size)
stopifnot(
  all(abs(sz_m - sz_l) < 1e-6),
  all(gb_m$data[[1]]$shape == 21), all(gb_l$data[[1]]$shape == 21),
  all(abs(gb_m$data[[1]]$stroke - 0.55) < 1e-9), all(abs(gb_l$data[[1]]$stroke - 0.55) < 1e-9)
)

df_cb <- data.frame(x = 0.70, y = seq(lim_lo, lim_hi, length.out = 80))
tk_df <- data.frame(y = brks, lbl = sprintf(fmt_bk, brks))
y_span <- max(lim_hi - lim_lo, 1e-4)
p_cbar <- ggplot2::ggplot(df_cb, ggplot2::aes(x = x, y = y, fill = y)) +
  ggplot2::geom_tile(width = 0.50) +
  ggplot2::scale_fill_gradientn(colours = pal_prgn_rev, limits = c(lim_lo, lim_hi)) +
  ggplot2::geom_text(data = tk_df, ggplot2::aes(x = 1.15, y = y, label = lbl), inherit.aes = FALSE, hjust = 0, size = (leg_fs - 0.6) / 2.845, colour = "#111111") +
  ggplot2::annotate("text", x = 0.35, y = lim_hi + 0.10 * y_span, label = "Communication\nProbability", hjust = 0, vjust = 0, lineheight = 0.90, size = (leg_fs - 0.5) / 2.845, colour = "#111111") +
  ggplot2::coord_cartesian(xlim = c(0.25, 3.6), ylim = c(lim_lo - 0.06 * y_span, lim_hi + 0.44 * y_span), clip = "off") +
  ggplot2::theme_void() + ggplot2::theme(legend.position = "none", plot.margin = ggplot2::margin(2, 2, 2, 2))

p_leg <- if (identical(leg_order, "cbar_left")) {
  cowplot::plot_grid(p_cbar, p_prob, ncol = 2, rel_widths = c(0.54, 0.46))
} else {
  cowplot::plot_grid(p_prob, p_cbar, ncol = 2, rel_widths = c(0.46, 0.54))
}

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.8, min(9.5, 2.2 + max_y * 0.065 + nx * 0.28))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.6, min(9.0, 2.1 + ny * 0.30 + max_x * 0.055))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

leg_w <- min(0.40, max(0.28, 1.95 / w_in))
leg_h <- min(0.22, max(0.15, 1.05 / h_in))
p_out <- cowplot::ggdraw(p_main) + cowplot::draw_plot(p_leg, x = 0.01, y = 0.008, width = leg_w, height = leg_h)

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_out, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_out, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_out, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
