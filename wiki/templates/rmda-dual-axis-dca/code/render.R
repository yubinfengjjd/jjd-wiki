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
  library(rmda)
})

cli <- parse_cli()
st <- load_style(cli$style, list(
  width = 4.2, height = 4.1, dpi = 300,
  title = "",
  cohort = "",
  palette = c("#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1", "#E69F00", "#0072B2"),
  standardize = TRUE,
  ylim_min = -999,
  font_size = 10.0
))

df <- utils::read.csv(file.path(cli$data, "binary-ml-predictions.csv"), stringsAsFactors = FALSE, check.names = FALSE)
stopifnot(all(c("cohort", "model_id") %in% colnames(df)))
coh <- if (nzchar(st$cohort) && st$cohort %in% df$cohort) st$cohort else df$cohort[1]
df <- df[df$cohort == coh, , drop = FALSE]

stopifnot("curve_type" %in% colnames(df), "curve_role" %in% colnames(df))
dca <- df[tolower(as.character(df$curve_type)) == "dca", , drop = FALSE]
dca$curve_role <- tolower(trimws(as.character(dca$curve_role)))
dca <- dca[is.finite(dca$x_val) & is.finite(dca$y_val), , drop = FALSE]

models <- unique(as.character(dca$model_id[dca$curve_role == "model"]))
stopifnot(length(models) >= 1L)
pal <- stats::setNames(recycle_pal(unlist(st$palette), length(models)), models)

d_all  <- dca[dca$curve_role == "treat_all", , drop = FALSE]
d_none <- dca[dca$curve_role == "treat_none", , drop = FALSE]
# Deduplicate treat_all/treat_none to a single curve
if (nrow(d_all) > 0L) {
  d_all <- d_all[d_all$model_id == d_all$model_id[1], , drop = FALSE]
  d_all <- d_all[order(d_all$x_val), , drop = FALSE]
} else {
  xs <- sort(unique(dca$x_val[dca$curve_role == "model"]))
  d_all <- data.frame(x_val = xs, y_val = 0.5 - 0.5 * xs / pmax(1 - xs, 1e-4))
}
if (nrow(d_none) > 0L) {
  d_none <- d_none[d_none$model_id == d_none$model_id[1], , drop = FALSE]
  d_none <- d_none[order(d_none$x_val), , drop = FALSE]
} else {
  xs <- sort(unique(dca$x_val[dca$curve_role == "model"]))
  d_none <- data.frame(x_val = xs, y_val = 0)
}

prev_rho <- d_all$y_val[which.min(abs(d_all$x_val - 0.0))]
if (!is.finite(prev_rho) || prev_rho <= 0) prev_rho <- 1.0

short_lbl <- function(s) {
  s <- gsub("Stepglm\\[backward\\]", "Step[bwd]", s)
  s <- gsub("Stepglm\\[both\\]", "Step[both]", s)
  ifelse(nchar(s) > 20L, paste0(substr(s, 1L, 17L), "..."), s)
}
short_names <- short_lbl(models)
use_std <- isTRUE(st$standardize)

make_dc <- function(mod_name, lbl) {
  dm <- dca[dca$curve_role == "model" & dca$model_id == mod_name, , drop = FALSE]
  dm <- dm[order(dm$x_val), , drop = FALSE]
  mk <- function(sub_d, m_lbl) {
    data.frame(
      thresholds = sub_d$x_val,
      FPF = NA_real_, TPF = NA_real_,
      NB  = sub_d$y_val,
      sNB = sub_d$y_val / prev_rho,
      rho = prev_rho,
      TPR = NA_real_, FPR = NA_real_,
      model = m_lbl,
      NB_lower = NA_real_, NB_upper = NA_real_,
      sNB_lower = NA_real_, sNB_upper = NA_real_,
      stringsAsFactors = FALSE
    )
  }
  dd <- rbind(mk(dm, lbl), mk(d_all, "All"), mk(d_none, "None"))
  structure(list(derived.data = dd, policy = "opt-in", confidence.intervals = "none"), class = "decision_curve")
}

dc_list <- lapply(seq_along(models), function(i) make_dc(models[i], short_names[i]))

# Adaptive ylim covering negative net-benefit tails (e.g. -0.15) cleanly without clipping!
all_model_vals <- unlist(lapply(dc_list, function(dc) {
  dd <- dc$derived.data
  dd <- dd[!(dd$model %in% c("All", "None")) & dd$thresholds <= 0.90, , drop = FALSE]
  if (use_std) dd$sNB else dd$NB
}))
min_tail <- suppressWarnings(min(all_model_vals, na.rm = TRUE))
max_top  <- suppressWarnings(max(c(all_model_vals, if (use_std) 1.0 else prev_rho), na.rm = TRUE))
if (!is.finite(min_tail)) min_tail <- -0.10
if (as.numeric(st$ylim_min) > -500) {
  y_lo <- as.numeric(st$ylim_min)
} else {
  y_lo <- max(-0.55, min(-0.10, floor((min_tail - 0.04) * 20) / 20))
}
y_hi <- max(if (use_std) 1.02 else prev_rho * 1.05, max_top * 1.04)
ylab_txt <- if (use_std) "Standardized Net Benefit" else "Net Benefit"
n_m <- length(models)

draw_dca <- function() {
  old_par <- graphics::par(no.readonly = TRUE)
  on.exit(graphics::par(old_par), add = TRUE)
  top_mar <- if (nzchar(st$title)) 2.0 else 0.95
  graphics::par(
    mar      = c(4.95, 3.20, top_mar, 0.55),
    mgp      = c(1.75, 0.40, 0),
    tcl      = -0.26,
    cex.axis = 0.78,
    cex.lab  = 0.92,
    font.lab = 2,
    bg       = "white",
    col.axis = "#111111",
    col.lab  = "#111111"
  )
  rmda::plot_decision_curve(
    dc_list,
    curve.names          = short_names,
    cost.benefit.axis    = FALSE,
    standardize          = use_std,
    confidence.intervals = FALSE,
    col                  = c(unname(pal[models]), "#888888", "#111111"),
    lty                  = c(rep(1L, n_m), 2L, 1L),
    lwd                  = c(rep(1.85, n_m), 1.35, 1.35),
    xlim                 = c(0, 1),
    ylim                 = c(y_lo, y_hi),
    xlab                 = "",
    ylab                 = ylab_txt,
    legend.position      = "none"
  )
  if (nzchar(st$title)) {
    graphics::title(main = st$title, cex.main = 1.02, font.main = 2, col.main = "#111111", line = 0.65)
  }
  graphics::mtext("High Risk Threshold", side = 1, line = 1.50, font = 2, cex = 0.86, col = "#111111")
  op_cb <- graphics::par(cex.axis = 0.66, mgp = c(1.70, 0.36, 0))
  rmda:::Add_CostBenefit_Axis(
    xlim            = c(0, 1),
    cost.benefits   = c("1:100", "1:4", "2:3", "3:2", "4:1", "100:1"),
    n.cost.benefits = 6L,
    line            = 2.68,
    policy          = "opt-in"
  )
  graphics::par(op_cb)
  graphics::mtext("Cost:Benefit Ratio", side = 1, line = 3.92, font = 2, cex = 0.86, col = "#111111")

  leg_cex <- if (n_m <= 5L) 0.58 else 0.50
  graphics::legend(
    "topright",
    legend    = c(short_names, "All", "None"),
    col       = c(unname(pal[models]), "#888888", "#111111"),
    lty       = c(rep(1L, n_m), 2L, 1L),
    lwd       = c(rep(1.85, n_m), 1.35, 1.35),
    bty       = "n",
    cex       = leg_cex,
    text.font = 2,
    text.col  = "#111111",
    seg.len   = 1.20,
    x.intersp = 0.45,
    y.intersp = 1.12,
    inset     = c(0.008, 0.008)
  )
}

save_base_all(draw_dca, cli$out, as.numeric(st$width), as.numeric(st$height), as.integer(st$dpi))
