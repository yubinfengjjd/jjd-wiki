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
  library(scales)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 3.9, height = 3.9, dpi = 300,
  title = "Calibration Curves",
  cohort = "",
  palette = c("#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2"),
  n_bins = 10,
  font_size = 10.2
))

df <- utils::read.csv(file.path(cli$data, "binary-ml-predictions.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cohort", "model_id") %in% colnames(df)))
coh <- if (nzchar(st$cohort) && st$cohort %in% df$cohort) st$cohort else df$cohort[1]
df <- df[df$cohort == coh, , drop = FALSE]

has_cal <- "curve_type" %in% colnames(df) && any(tolower(as.character(df$curve_type)) == "calibration", na.rm = TRUE)
if (has_cal) {
  sub <- df[tolower(as.character(df$curve_type)) == "calibration" & is.finite(df$x_val) & is.finite(df$y_val), , drop = FALSE]
  cal_df <- data.frame(model_id = as.character(sub$model_id), x = as.numeric(sub$x_val), y = as.numeric(sub$y_val), stringsAsFactors = FALSE)
} else {
  stopifnot(all(c("y_true", "y_prob") %in% colnames(df)))
  nb <- max(3L, as.integer(st$n_bins))
  mods0 <- unique(as.character(df$model_id))
  cal_df <- dplyr::bind_rows(lapply(mods0, function(m) {
    dm <- df[df$model_id == m & is.finite(df$y_true) & is.finite(df$y_prob), , drop = FALSE]
    brks <- unique(stats::quantile(dm$y_prob, probs = seq(0, 1, length.out = nb + 1L), na.rm = TRUE))
    if (length(brks) < 3L) brks <- seq(0, 1, length.out = min(nb, 5L) + 1L)
    dm$bin <- cut(dm$y_prob, breaks = brks, include.lowest = TRUE)
    dm %>%
      dplyr::group_by(bin) %>%
      dplyr::summarise(x = mean(y_prob, na.rm = TRUE), y = mean(as.integer(y_true > 0), na.rm = TRUE), .groups = "drop") %>%
      dplyr::mutate(model_id = m) %>%
      dplyr::select(model_id, x, y)
  }))
}

mods <- unique(cal_df$model_id)
cal_df$model_id <- factor(cal_df$model_id, levels = mods)
cal_df <- cal_df %>% dplyr::arrange(model_id, x)
pal <- stats::setNames(recycle_pal(unlist(st$palette), length(mods)), mods)
short_lbl <- function(s) {
  s <- gsub("Stepglm\\[backward\\]", "Step[bwd]", s)
  s <- gsub("Stepglm\\[both\\]", "Step[both]", s)
  ifelse(nchar(s) > 20L, paste0(substr(s, 1L, 17L), "..."), s)
}

fs <- as.numeric(st$font_size)
leg_txt_sz <- if (length(mods) <= 5L) fs * 0.66 else fs * 0.58

p <- ggplot2::ggplot(cal_df, ggplot2::aes(x = x, y = y, color = model_id)) +
  ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.65) +
  ggplot2::geom_line(linewidth = 1.00) +
  ggplot2::geom_point(size = 2.00) +
  ggplot2::scale_color_manual(values = pal, labels = short_lbl, name = NULL) +
  ggplot2::scale_x_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.2), labels = sprintf("%.1f", seq(0, 1, 0.2)), expand = c(0.02, 0.02)) +
  ggplot2::scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.2), labels = sprintf("%.1f", seq(0, 1, 0.2)), expand = c(0.02, 0.02)) +
  ggplot2::coord_equal() +
  ggplot2::labs(title = st$title, x = "Predicted Probability", y = "Observed Risk") +
  ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background      = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background     = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line            = ggplot2::element_blank(),
    panel.border         = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 1.00),
    panel.grid.major     = ggplot2::element_line(colour = "#E6E6E6", linewidth = 0.45),
    axis.ticks           = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length    = grid::unit(3.8, "pt"),
    legend.position      = c(0.025, 0.975),
    legend.justification = c(0, 1),
    legend.key.width     = grid::unit(9.0, "pt"),
    legend.key.height    = grid::unit(8.5, "pt"),
    legend.text          = ggplot2::element_text(size = leg_txt_sz, face = "bold", colour = "#111111"),
    legend.background    = ggplot2::element_rect(fill = scales::alpha("white", 0.96), colour = "#111111", linewidth = 0.45),
    legend.margin        = ggplot2::margin(2, 4, 2, 3),
    axis.text            = ggplot2::element_text(size = fs * 0.94, colour = "#111111"),
    axis.title           = ggplot2::element_text(size = fs * 1.08, face = "bold", colour = "#111111"),
    plot.title           = ggplot2::element_text(size = fs * 1.15, face = "bold", hjust = 0.5, colour = "#111111", margin = ggplot2::margin(b = 5)),
    plot.margin          = ggplot2::margin(8, 8, 4, 6)
  )

save_ggplot_all(p, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
