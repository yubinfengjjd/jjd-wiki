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
  library(survival)
  library(survminer)
  library(cowplot)
  library(grid)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 5.6, height = 4.1, dpi = 300,
  xlab = "Time (months)",
  ylab = "Survival probability",
  stratum_title = "Overall",
  palette = c("#CC2E2B", "#1D70B8", "#2CA02C", "#9467BD"),
  censor_size = 3.8,
  font_size = 11.0
))

df <- utils::read.csv(file.path(cli$data, "survival-time-event-group.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("time", "event", "group") %in% colnames(df)))
df <- df[is.finite(df$time) & is.finite(df$event) & !is.na(df$group), , drop = FALSE]
df$event <- as.integer(df$event > 0)

if (!("stratum" %in% colnames(df)) || all(is.na(df$stratum) | !nzchar(trimws(as.character(df$stratum))))) {
  df$stratum <- as.character(st$stratum_title)
}
strata_lvls <- unique(as.character(df$stratum))
grp_lvls <- unique(as.character(df$group))
n_grp <- length(grp_lvls)
pal <- stats::setNames(recycle_pal(unlist(st$palette), n_grp), grp_lvls)
fs <- as.numeric(st$font_size)

# Compute shared x/y limits across all strata for visual parity
x_max_raw <- max(df$time, na.rm = TRUE)
x_step <- pretty(c(0, x_max_raw), n = 4)
x_step_by <- if (length(x_step) >= 2L) x_step[2] - x_step[1] else max(1, round(x_max_raw / 4))
x_hi <- max(x_max_raw * 1.04, max(x_step))

min_surv_all <- 1.0
for (s in strata_lvls) {
  sub <- df[df$stratum == s, , drop = FALSE]
  sub$group_f <- factor(sub$group, levels = grp_lvls)
  f0 <- survival::survfit(survival::Surv(time, event) ~ group_f, data = sub)
  if (length(f0$surv) > 0L) min_surv_all <- min(min_surv_all, min(f0$surv, na.rm = TRUE))
}
y_lo <- if (min_surv_all > 0.52) max(0.0, floor((min_surv_all - 0.16) * 10) / 10) else 0.0
y_hi <- 1.03

km_theme <- ggplot2::theme_classic(base_size = fs, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.95),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length = grid::unit(3.8, "pt"),
    axis.text         = ggplot2::element_text(colour = "#111111", size = fs * 0.94),
    axis.title        = ggplot2::element_text(colour = "#111111", size = fs * 1.08)
  )

make_stratum_panel <- function(st_val, show_y) {
  dp <- df[df$stratum == st_val, , drop = FALSE]
  present_grps <- grp_lvls[grp_lvls %in% unique(dp$group)]
  dp$group_f <- factor(dp$group, levels = present_grps)
  fit <- survival::survfit(survival::Surv(time, event) ~ group_f, data = dp)
  p_lr <- if (length(present_grps) >= 2L) {
    sd_obj <- survival::survdiff(survival::Surv(time, event) ~ group_f, data = dp)
    1 - stats::pchisq(sd_obj$chisq, df = length(present_grps) - 1L)
  } else {
    NA_real_
  }

  g_obj <- survminer::ggsurvplot(
    fit           = fit,
    data          = dp,
    palette       = unname(pal[present_grps]),
    size          = 1.25,
    censor        = TRUE,
    censor.shape  = "+",
    censor.size   = as.numeric(st$censor_size),
    conf.int      = FALSE,
    pval          = FALSE,
    legend        = "none",
    xlim          = c(0, x_hi),
    break.time.by = x_step_by,
    ylim          = c(y_lo, y_hi),
    xlab          = st$xlab,
    ylab          = if (show_y) st$ylab else "",
    ggtheme       = km_theme
  )

  # Check if early survival drops into bottom-left corner; if so put legend in top-right!
  s_early <- fit$surv[fit$time <= 0.55 * x_hi]
  min_early <- if (length(s_early) > 0L) min(s_early, na.rm = TRUE) else 1.0
  y_span <- y_hi - y_lo
  use_tr_leg <- (min_early < y_lo + 0.34 * y_span)

  p_km <- g_obj$plot +
    ggplot2::scale_x_continuous(limits = c(0, x_hi), breaks = x_step[x_step <= x_hi], expand = c(0.03, 0)) +
    ggplot2::scale_y_continuous(limits = c(y_lo, y_hi), expand = c(0.01, 0))

  # Draw crisp equal-size inline legend + log-rank P
  n_g <- length(present_grps)
  line_dy <- 0.088 * y_span
  leg_fs <- if (length(strata_lvls) >= 3L) fs * 0.74 else fs * 0.84

  if (!use_tr_leg) {
    y_start <- y_lo + (0.14 + n_g * 0.088) * y_span
    for (k in seq_len(n_g)) {
      g_nm <- present_grps[k]
      n_k <- sum(dp$group == g_nm)
      yk <- y_start - (k - 1) * line_dy
      p_km <- p_km +
        ggplot2::annotate("segment", x = 0.02 * x_hi, xend = 0.12 * x_hi, y = yk, yend = yk,
                          colour = pal[[g_nm]], linewidth = 1.25) +
        ggplot2::annotate("text", x = 0.145 * x_hi, y = yk, hjust = 0, vjust = 0.5,
                          size = pt2mm(leg_fs), colour = "#111111",
                          label = sprintf("%s (n=%d)", g_nm, n_k))
    }
    p_km <- p_km +
      ggplot2::annotate("text", x = 0.03 * x_hi, y = y_lo + 0.075 * y_span, hjust = 0, vjust = 0.5,
                        size = pt2mm(fs * 0.96), colour = "#111111", parse = TRUE,
                        label = fmt_p_expr(p_lr))
  } else {
    y_start <- y_hi - 0.06 * y_span
    for (k in seq_len(n_g)) {
      g_nm <- present_grps[k]
      n_k <- sum(dp$group == g_nm)
      yk <- y_start - (k - 1) * line_dy
      p_km <- p_km +
        ggplot2::annotate("segment", x = 0.48 * x_hi, xend = 0.57 * x_hi, y = yk, yend = yk,
                          colour = pal[[g_nm]], linewidth = 1.25) +
        ggplot2::annotate("text", x = 0.595 * x_hi, y = yk, hjust = 0, vjust = 0.5,
                          size = pt2mm(leg_fs), colour = "#111111",
                          label = sprintf("%s (n=%d)", g_nm, n_k))
    }
    p_km <- p_km +
      ggplot2::annotate("text", x = 0.50 * x_hi, y = y_start - n_g * line_dy - 0.02 * y_span, hjust = 0, vjust = 0.5,
                        size = pt2mm(fs * 0.92), colour = "#111111", parse = TRUE,
                        label = fmt_p_expr(p_lr))
  }

  p_km <- p_km + ggplot2::theme(
    axis.text.y  = if (show_y) ggplot2::element_text(size = fs * 0.92, colour = "#111111") else ggplot2::element_blank(),
    axis.ticks.y = if (show_y) ggplot2::element_line(colour = "#111111", linewidth = 0.80) else ggplot2::element_blank(),
    axis.line.y  = if (show_y) ggplot2::element_line(colour = "#111111", linewidth = 0.95) else ggplot2::element_blank(),
    plot.margin  = ggplot2::margin(3, 6, 4, if (show_y) 8 else 4)
  )

  p_strip <- ggplot2::ggplot() +
    ggplot2::annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "white", colour = "#111111", linewidth = 1.00) +
    ggplot2::annotate("text", x = 0.5, y = 0.5, label = st_val, size = pt2mm(fs * 1.20),
                      fontface = "bold.italic", colour = "#111111") +
    ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.margin = ggplot2::margin(8, 6, 2, if (show_y) 48 else 4))

  cowplot::plot_grid(p_strip, p_km, ncol = 1, rel_heights = c(0.145, 0.855))
}

panels <- lapply(seq_along(strata_lvls), function(i) make_stratum_panel(strata_lvls[i], i == 1L))
rel_w <- if (length(panels) == 1L) 1.0 else c(1.18, rep(1.0, length(panels) - 1L))
p_all <- cowplot::plot_grid(plotlist = panels, nrow = 1, rel_widths = rel_w) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

w_use <- as.numeric(st$width)
if (length(strata_lvls) >= 3L && w_use < 7.2) w_use <- 7.5
save_ggplot_all(p_all, cli$out, w_use, as.numeric(st$height), as.integer(st$dpi))
