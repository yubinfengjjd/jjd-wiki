#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(patchwork)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1L]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
if (!length(script_arg)) stop("Unable to resolve template root from --file= argument.")
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1L]), winslash = "/", mustWork = TRUE)))
source(file.path(tpl_root, "code", "rwiki_table.R"))

data_dir <- get_arg("--data")
out_dir <- get_arg("--out")
style_arg <- get_arg("--style")
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_arg) && nzchar(style_arg)) {
  ov <- jsonlite::fromJSON(style_arg, simplifyVector = FALSE)
  for (nm in names(ov)) if (is.null(ov[[nm]])) style[nm] <- list(NULL) else style[[nm]] <- ov[[nm]]
}
st <- function(nm, default = NULL) {
  x <- style[[nm]]
  if (is.null(x) || length(x) == 0L) default else x
}

um <- function(x) gsub("-", "\u2212", format(x, trim = TRUE, scientific = FALSE, digits = 4))
save_all <- function(p, out, width, height, dpi) {
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  grDevices::png(file.path(out, "figure.png"), width = width, height = height, units = "in", res = dpi, bg = "white")
  print(p); grDevices::dev.off()
  grDevices::cairo_pdf(file.path(out, "figure.pdf"), width = width, height = height, bg = "white")
  print(p); grDevices::dev.off()
  grDevices::svg(file.path(out, "figure.svg"), width = width, height = height, bg = "white")
  print(p); grDevices::dev.off()
}
corner_pick <- function(x, y, pref) {
  xr <- range(x, finite = TRUE); yr <- range(y, finite = TRUE)
  if (diff(xr) == 0 || diff(yr) == 0) return("bottom")
  nx <- (x - xr[1]) / diff(xr); ny <- (y - yr[1]) / diff(yr)
  box <- list(
    tr = nx >= 0.70 & ny >= 0.70,
    br = nx >= 0.70 & ny <= 0.30,
    bl = nx <= 0.30 & ny <= 0.30,
    tl = nx <= 0.30 & ny >= 0.70
  )
  counts <- vapply(box, sum, integer(1L))
  free <- pref[counts[pref] == 0L]
  if (length(free)) free[1L] else "bottom"
}
legend_theme <- function(pos) {
  pos <- switch(pos, topright = "tr", bottomright = "br", bottomleft = "bl", topleft = "tl", pos)
  if (pos %in% c("bottom", "right", "top", "left", "none")) return(theme(legend.position = pos))
  xy <- list(tr = c(0.98, 0.98), br = c(0.98, 0.02), bl = c(0.02, 0.02), tl = c(0.02, 0.98))[[pos]]
  if (is.null(xy)) stop("Unsupported legend_position: ", pos)
  jd <- list(tr = c(1, 1), br = c(1, 0), bl = c(0, 0), tl = c(0, 1))[[pos]]
  theme(
    legend.position = "inside", legend.position.inside = xy, legend.justification.inside = jd,
    legend.background = element_rect(fill = "white", color = "grey55", linewidth = 0.3),
    legend.key = element_rect(fill = "white", color = NA)
  )
}

tab <- spec$tables[[1L]]
table_name <- if (!is.null(tab$filename)) tab$filename else paste0(tab$interface, ".csv")
path <- file.path(data_dir, table_name)
if (!file.exists(path)) stop("Missing input table: ", path)

req <- c("epoch", "train_loss", "validation_loss", "train_accuracy", "validation_accuracy")
df <- rwiki_read_table(path, required_cols = req)
df$epoch <- rwiki_check_int_order(df$epoch, "epoch", unique = TRUE)
if (any(df$epoch < 1)) stop("epoch must be positive")
for (cc in req[-1]) df[[cc]] <- rwiki_check_finite_range(df[[cc]], cc)
df <- df[order(df$epoch), , drop = FALSE]
acc_all <- c(df$train_accuracy, df$validation_accuracy)
if (any(acc_all < 0 | acc_all > 100)) stop("accuracy columns must lie in [0, 1] or [0, 100]")
if (xor(max(df$train_accuracy) > 1, max(df$validation_accuracy) > 1) &&
    min(max(df$train_accuracy), max(df$validation_accuracy)) > 0) {
  stop("train_accuracy and validation_accuracy must use the same scale ([0, 1] or [0, 100])")
}
input_percent <- max(acc_all) > 1

acc_unit <- tolower(as.character(st("accuracy_unit", "percent")))
if (!acc_unit %in% c("percent", "proportion")) stop("accuracy_unit must be 'percent' or 'proportion'")
acc_scale <- if (acc_unit == "percent") {
  if (input_percent) 1 else 100
} else {
  if (input_percent) 0.01 else 1
}
ylab_acc <- if (acc_unit == "percent") "Accuracy (%)" else "Accuracy"
df$train_acc_plot <- df$train_accuracy * acc_scale
df$validation_acc_plot <- df$validation_accuracy * acc_scale

mk_long <- function(value1, value2, metric) {
  data.frame(
    epoch = rep(df$epoch, 2L),
    series = factor(rep(c("Train", "Validation"), each = nrow(df)), levels = c("Train", "Validation")),
    value = c(value1, value2),
    metric = metric
  )
}
loss_long <- mk_long(df$train_loss, df$validation_loss, "Loss")
acc_long <- mk_long(df$train_acc_plot, df$validation_acc_plot, "Accuracy")
line_colors <- c(Train = "#1F77B4", Validation = "#FF7F0E")

make_panel <- function(dd, title, ylab, pref) {
  lp <- tolower(as.character(st("legend_position", "auto")))
  if (lp == "auto") lp <- corner_pick(rep(df$epoch, 2L), dd$value, pref)
  ggplot(dd, aes(epoch, value, color = series)) +
    geom_line(linewidth = 0.9) +
    scale_color_manual(values = line_colors, drop = FALSE) +
    scale_x_continuous(labels = um, expand = expansion(mult = c(0.015, 0.03))) +
    scale_y_continuous(labels = um) +
    labs(title = title, x = "Epoch", y = ylab, color = NULL) +
    theme_bw(base_size = 10) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.8),
      panel.grid = element_blank(),
      plot.title = element_text(face = "bold", hjust = 0.5, size = 11),
      axis.ticks = element_line(color = "black"),
      legend.title = element_blank(),
      legend.text = element_text(size = 8),
      legend.key.width = grid::unit(0.38, "in")
    ) +
    legend_theme(lp)
}

p_loss <- make_panel(loss_long, "Loss Curve", "Loss", c("tr", "br", "bl", "tl"))
p_acc <- make_panel(acc_long, "Accuracy Curve", ylab_acc, c("br", "tr", "bl", "tl"))

if (isTRUE(st("show_best_val", FALSE))) {
  best_loss <- df$epoch[which.min(df$validation_loss)]
  best_acc <- df$epoch[which.max(df$validation_acc_plot)]
  p_loss <- p_loss + geom_vline(xintercept = best_loss, linetype = "dashed", color = "grey55", linewidth = 0.38)
  p_acc <- p_acc + geom_vline(xintercept = best_acc, linetype = "dashed", color = "grey55", linewidth = 0.38)
}

fig <- p_loss + p_acc + plot_layout(ncol = 2)
width_in <- as.numeric(st("width_in", 10.5))
height_in <- as.numeric(st("height_in", 4.4))
dpi <- as.numeric(st("dpi", 300))
save_all(fig, out_dir, width_in, height_in, dpi)
