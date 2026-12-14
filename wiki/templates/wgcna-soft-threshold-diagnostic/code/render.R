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
place_sel_label <- function(xs, ys, sx, sy, label, extra_y = numeric()) {
  xr <- range(xs, finite = TRUE); yr <- range(c(ys, extra_y), finite = TRUE)
  dx <- max(diff(xr), 1); dy <- max(diff(yr), 1e-6)
  x_lo <- xr[1] - 0.05 * dx; x_hi <- xr[2] + 0.05 * dx
  y_lo <- yr[1] - 0.05 * dy; y_hi <- yr[2] + 0.05 * dy
  nx <- (xs - x_lo) / (x_hi - x_lo); ny <- (ys - y_lo) / (y_hi - y_lo)
  snx <- (sx - x_lo) / (x_hi - x_lo); sny <- (sy - y_lo) / (y_hi - y_lo)
  bw <- min(0.32, 0.022 * nchar(label) + 0.06)
  bh <- 0.10
  cands <- list(
    list(ox =  0.055, oy =  0.075, hj = 0, vj = 0),
    list(ox = -0.055, oy =  0.075, hj = 1, vj = 0),
    list(ox =  0.055, oy = -0.075, hj = 0, vj = 1),
    list(ox = -0.055, oy = -0.075, hj = 1, vj = 1),
    list(ox =  0.000, oy =  0.100, hj = 0.5, vj = 0),
    list(ox =  0.000, oy = -0.100, hj = 0.5, vj = 1)
  )
  best <- NULL; best_score <- Inf
  for (cc in cands) {
    ax <- snx + cc$ox; ay <- sny + cc$oy
    bx0 <- ax - cc$hj * bw; bx1 <- bx0 + bw
    by0 <- ay - cc$vj * bh; by1 <- by0 + bh
    out_pen <- max(0, 0.02 - bx0) + max(0, bx1 - 0.98) + max(0, 0.02 - by0) + max(0, by1 - 0.98)
    hits <- sum(nx >= (bx0 - 0.025) & nx <= (bx1 + 0.025) & ny >= (by0 - 0.03) & ny <= (by1 + 0.03))
    line_pen <- sum(vapply(extra_y, function(ly) {
      lny <- (ly - y_lo) / (y_hi - y_lo)
      if (lny >= (by0 - 0.015) && lny <= (by1 + 0.015)) 0.4 else 0
    }, numeric(1L)))
    score <- out_pen * 1000 + hits * 10 + line_pen
    if (score < best_score) {
      best_score <- score
      lx <- x_lo + max(0.02 + cc$hj * bw, min(0.98 - (1 - cc$hj) * bw, ax)) * (x_hi - x_lo)
      ly <- y_lo + max(0.02 + cc$vj * bh, min(0.98 - (1 - cc$vj) * bh, ay)) * (y_hi - y_lo)
      best <- list(x = lx, y = ly, hjust = cc$hj, vjust = cc$vj)
    }
  }
  best
}

tab <- spec$tables[[1L]]
table_name <- if (!is.null(tab$filename)) tab$filename else paste0(tab$interface, ".csv")
path <- file.path(data_dir, table_name)
if (!file.exists(path)) stop("Missing input table: ", path)

df <- rwiki_read_table(path, required_cols = c("power", "SFT.R.sq", "mean.k"))
df$power <- rwiki_check_int_order(df$power, "power", unique = TRUE)
if (any(df$power < 1)) stop("power must be positive")
df$SFT.R.sq <- rwiki_check_prob(df$SFT.R.sq, "SFT.R.sq")
df$mean.k <- rwiki_check_finite_range(df$mean.k, "mean.k", min = 0)
if ("slope" %in% names(df)) df$slope <- rwiki_check_finite_range(df$slope, "slope")
df <- df[order(df$power), , drop = FALSE]

signed_r2 <- isTRUE(st("signed_r2", TRUE))
use_signed <- signed_r2 && "slope" %in% names(df)
df$r2_plot <- if (use_signed) -sign(df$slope) * df$SFT.R.sq else df$SFT.R.sq
r2_label <- if (use_signed) "Scale Free Topology Model Fit, signed R²" else "Scale Free Topology Model Fit, R²"
r2_cutoff <- as.numeric(st("r2_cutoff", 0.8))

raw_sel <- st("selected_power", NULL)
if (!is.null(raw_sel)) {
  selected <- suppressWarnings(as.numeric(raw_sel))
  if (length(selected) != 1L || !is.finite(selected)) {
    stop("style.selected_power must be a single finite power value")
  }
  if (!any(df$power == selected)) {
    stop(sprintf("style.selected_power (%s) is absent from input table power column (%s)",
                 as.character(raw_sel), paste(df$power, collapse = ", ")))
  }
} else {
  selected <- NA_real_
  if ("selected_soft_power" %in% names(df)) {
    flag <- df$selected_soft_power
    if (is.character(flag)) flag <- toupper(flag) %in% c("TRUE", "T", "1", "YES")
    hit <- which(isTRUE(flag) | flag %in% TRUE)
    if (length(hit) > 1L) stop("selected_soft_power may mark at most one row")
    if (length(hit) == 1L) selected <- df$power[hit]
  }
}
sel <- df[which(df$power == selected), , drop = FALSE]

r2_panel <- ggplot(df, aes(power, r2_plot)) +
  geom_hline(yintercept = r2_cutoff, color = "#FF0000", linewidth = 0.75, linetype = "solid") +
  geom_point(color = "#7AC5CD", size = 3.6) +
  labs(title = "Scale independence", x = "Soft Threshold (power)", y = r2_label) +
  scale_x_continuous(breaks = df$power, labels = um) +
  scale_y_continuous(labels = um) +
  theme_bw(base_size = 10) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.8),
    panel.grid.major = element_line(color = "grey82", linetype = "dotted"),
    panel.grid.minor = element_blank(),
    plot.title = element_text(face = "bold", hjust = 0.5),
    axis.ticks = element_line(color = "black")
  )

mean_panel <- ggplot(df, aes(power, mean.k)) +
  geom_point(color = "#7AC5CD", size = 3.6) +
  labs(title = "Mean connectivity", x = "Soft Threshold (power)", y = "Mean Connectivity") +
  scale_x_continuous(breaks = df$power, labels = um) +
  scale_y_continuous(labels = um) +
  theme_bw(base_size = 10) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.8),
    panel.grid.major = element_line(color = "grey82", linetype = "dotted"),
    panel.grid.minor = element_blank(),
    plot.title = element_text(face = "bold", hjust = 0.5),
    axis.ticks = element_line(color = "black")
  )

if (nrow(sel)) {
  label <- paste0("power = ", sel$power[1L])
  p1 <- place_sel_label(df$power, df$r2_plot, sel$power[1L], sel$r2_plot[1L], label, extra_y = r2_cutoff)
  p2 <- place_sel_label(df$power, df$mean.k, sel$power[1L], sel$mean.k[1L], label)
  r2_panel <- r2_panel +
    geom_point(data = sel, aes(power, r2_plot), shape = 21, fill = NA, color = "#D62728", stroke = 1.2, size = 5.2) +
    annotate("segment", x = sel$power[1L], y = sel$r2_plot[1L], xend = p1$x, yend = p1$y, color = "#D62728", linewidth = 0.35) +
    annotate("label", x = p1$x, y = p1$y, label = label, hjust = p1$hjust, vjust = p1$vjust, color = "#D62728", fill = "white", linewidth = 0.25, size = 3.1, label.padding = grid::unit(0.16, "lines"))
  mean_panel <- mean_panel +
    geom_point(data = sel, aes(power, mean.k), shape = 21, fill = NA, color = "#D62728", stroke = 1.2, size = 5.2) +
    annotate("segment", x = sel$power[1L], y = sel$mean.k[1L], xend = p2$x, yend = p2$y, color = "#D62728", linewidth = 0.35) +
    annotate("label", x = p2$x, y = p2$y, label = label, hjust = p2$hjust, vjust = p2$vjust, color = "#D62728", fill = "white", linewidth = 0.25, size = 3.1, label.padding = grid::unit(0.16, "lines"))
}

fig <- r2_panel + mean_panel + plot_layout(ncol = 2)
width_in <- as.numeric(st("width_in", 10.0))
height_in <- as.numeric(st("height_in", 4.9))
dpi <- as.numeric(st("dpi", 300))
save_all(fig, out_dir, width_in, height_in, dpi)
