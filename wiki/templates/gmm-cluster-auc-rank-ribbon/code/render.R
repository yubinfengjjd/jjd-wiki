#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(ggridges)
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
wrap_token <- function(x, width = 24) {
  width <- max(8L, as.integer(width))
  vapply(as.character(x), function(s) {
    if (is.na(s) || nchar(s, type = "chars") <= width) return(s)
    parts <- unlist(strsplit(s, "(?<=[ _/\\-])", perl = TRUE), use.names = FALSE)
    parts <- parts[nzchar(parts)]
    parts <- unlist(lapply(parts, function(z) {
      n <- nchar(z, type = "chars")
      if (n <= width) return(z)
      at <- seq(1L, n, by = width)
      substring(z, at, pmin(at + width - 1L, n))
    }), use.names = FALSE)
    lines <- character(); cur <- ""
    for (z in parts) {
      cand <- if (nzchar(cur)) paste0(cur, z) else z
      if (nchar(cand, type = "chars") <= width) cur <- cand else {
        if (nzchar(cur)) lines <- c(lines, cur)
        cur <- sub("^\\s+", "", z)
      }
    }
    if (nzchar(cur)) lines <- c(lines, cur)
    paste(lines, collapse = "\n")
  }, character(1L))
}
save_all <- function(p, out, width, height, dpi) {
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  grDevices::png(file.path(out, "figure.png"), width = width, height = height, units = "in", res = dpi, bg = "white")
  print(p); grDevices::dev.off()
  grDevices::cairo_pdf(file.path(out, "figure.pdf"), width = width, height = height, bg = "white")
  print(p); grDevices::dev.off()
  grDevices::svg(file.path(out, "figure.svg"), width = width, height = height, bg = "white")
  print(p); grDevices::dev.off()
}

tab <- spec$tables[[1L]]
table_name <- if (!is.null(tab$filename)) tab$filename else paste0(tab$interface, ".csv")
path <- file.path(data_dir, table_name)
if (!file.exists(path)) stop("Missing input table: ", path)

df <- rwiki_read_table(path, required_cols = c("model_index", "auc"), char_cols = "model_index")
if (anyDuplicated(df$model_index)) stop("model_index must be unique")
df$auc <- rwiki_check_prob(df$auc, "auc")
if ("classification" %in% names(df)) {
  cls <- unique(as.character(df$classification))
  cls <- cls[!is.na(cls) & nzchar(cls)]
  if (length(cls) != 1L) stop("classification must contain exactly one selected cluster")
  inferred_label <- cls
  if (!grepl("cluster", inferred_label, ignore.case = TRUE)) inferred_label <- paste("Cluster", inferred_label)
} else inferred_label <- "Selected Cluster"
cluster_label <- as.character(st("cluster_label", inferred_label))

n <- nrow(df)
# Always enforce AUC-consistent descending rank and true peak (allowing ties)
use_given_rank <- FALSE
if ("rank_within_selected_cluster" %in% names(df)) {
  rk_try <- tryCatch(rwiki_check_int_order(df$rank_within_selected_cluster, "rank_within_selected_cluster", unique = TRUE), error = function(e) NULL)
  if (!is.null(rk_try) && all(rk_try >= 1 & rk_try <= n)) {
    ord_g <- order(rk_try, df$model_index)
    if (all(diff(df$auc[ord_g]) <= 1e-12)) {
      df <- df[ord_g, , drop = FALSE]
      df$rank <- rk_try[ord_g]
      use_given_rank <- TRUE
    }
  }
}
if (!use_given_rank) {
  df <- df[order(-df$auc, df$model_index), , drop = FALSE]
  df$rank <- seq_len(n)
}

max_auc <- max(df$auc)
tol <- max(1e-12, abs(max_auc) * 1e-12)
true_peaks <- which(abs(df$auc - max_auc) <= tol)
peak_idx <- true_peaks
if ("is_peak" %in% names(df)) {
  peak_flag <- if (is.logical(df$is_peak)) df$is_peak else tolower(as.character(df$is_peak)) %in% c("true", "t", "1", "yes")
  hit <- which(peak_flag)
  if (length(hit) >= 1L && all(hit %in% true_peaks)) peak_idx <- hit
}
peak <- df[peak_idx, , drop = FALSE]
peak_top <- peak[which.min(peak$rank), , drop = FALSE]

xmin <- min(df$auc); xmax <- max(df$auc)
xspan <- xmax - xmin
if (!is.finite(xspan) || xspan <= 0) xspan <- max(0.01, abs(xmax) * 0.05)
xlo <- xmin - xspan * 0.08
xhi <- xmax + xspan * 0.14

if (n >= 2L && length(unique(df$auc)) > 1L) {
  den <- stats::density(df$auc, n = 256L)
  dens <- data.frame(x = den$x, height = den$y / max(den$y) * 0.92)
} else {
  dens <- data.frame(x = c(xmin, xmax), height = c(0.1, 0.1))
}
p_density <- ggplot(dens, aes(x = x, y = 0, height = height)) +
  geom_ridgeline(fill = "grey80", color = "grey40", alpha = 0.75, linewidth = 0.65) +
  annotate("text", x = mean(c(xlo, xhi)), y = -0.02, label = paste0(n, " models"), fontface = "bold", size = 4.1, vjust = 1) +
  scale_x_continuous(limits = c(xlo, xhi), expand = c(0, 0)) +
  scale_y_continuous(limits = c(-0.05, 1.05), expand = c(0, 0)) +
  coord_cartesian(clip = "off") +
  theme_void(base_size = 10) +
  theme(plot.margin = margin(28, 2, 18, 8))

plot_df <- df[order(df$auc, -df$rank, df$model_index), , drop = FALSE]
line_df <- plot_df[, c("auc", "rank"), drop = FALSE]
if (isTRUE(st("smooth", FALSE)) && n >= 4L && length(unique(df$auc)) > 2L) {
  sm <- tryCatch({
    grid_x <- seq(min(df$auc), max(df$auc), length.out = max(80L, n * 3L))
    fit <- stats::loess(rank ~ auc, data = df, span = as.numeric(st("smooth_span", 0.75)))
    pred <- as.numeric(stats::predict(fit, newdata = data.frame(auc = grid_x)))
    if (any(!is.finite(pred))) stop("non-finite loess prediction")
    bounded <- pmin(n, pmax(1, pred))
    # Enforce strictly decreasing rank with increasing AUC within [1, n]; reject flat plateaus
    iso <- stats::isoreg(grid_x, -bounded)
    mono_y <- pmin(n, pmax(1, -iso$yf))
    if (length(mono_y) != length(grid_x) || any(diff(mono_y) >= -1e-9) || min(mono_y) < 1 - 1e-9 || max(mono_y) > n + 1e-9) {
      stop("smoothed curve violated strict monotonicity or produced horizontal plateau; falling back to empirical path")
    }
    data.frame(auc = grid_x, rank = mono_y)
  }, error = function(e) NULL)
  if (!is.null(sm)) line_df <- sm
}

peak_label <- formatC(peak_top$auc[1L], format = "f", digits = 4L)
y_top_margin <- max(1.3, n * 0.068)
y_bot_margin <- max(0.6, n * 0.030)
# Place peak value cleanly in the dedicated white band above y = 0 so it never collides with dot, baseline, or curve
px <- peak_top$auc[1L]
lab_x <- px - xspan * 0.015
lab_y <- -y_top_margin * 0.48

p_rank <- ggplot(plot_df, aes(auc, rank)) +
  geom_hline(yintercept = 0, color = "#111111", linewidth = 1.6) +
  geom_ribbon(aes(ymin = 0, ymax = rank), fill = "#FFE7C5", alpha = 0.55) +
  geom_path(data = line_df, aes(auc, rank), color = "#EBA85B", linewidth = 1.8, lineend = "round") +
  geom_point(data = peak, aes(auc, rank), color = "#A3570B", size = 4.6) +
  annotate("text", x = lab_x, y = lab_y, label = peak_label, color = "#A0570D", fontface = "bold", size = 4.0, hjust = 1, vjust = 0.5) +
  scale_x_continuous(labels = um, limits = c(xlo, xhi), expand = c(0, 0)) +
  scale_y_reverse(labels = um, limits = c(n + y_bot_margin, -y_top_margin), expand = c(0, 0)) +
  labs(x = "AUC Value", y = "Model Rank (Descending)") +
  theme_bw(base_size = 10) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 1.4),
    panel.grid = element_blank(),
    axis.ticks = element_line(color = "black"),
    axis.text = element_text(color = "black"),
    plot.margin = margin(28, 12, 8, 4)
  )

fig <- (p_density | p_rank) +
  plot_layout(widths = c(2, 4)) +
  plot_annotation(
    title = paste0("AUC Ranking of ", wrap_token(cluster_label, as.numeric(st("cluster_label_wrap", 28))), " Models"),
    subtitle = paste0(n, " Models Ordered by AUC (Highest to Lowest)"),
    theme = theme(
      plot.title = element_text(face = "bold", hjust = 0.5, size = 14, lineheight = 1.05),
      plot.subtitle = element_text(color = "grey35", hjust = 0.5, size = 10.5)
    )
  )

width_in <- as.numeric(st("width_in", 6.8))
height_in <- as.numeric(st("height_in", 7.8))
width_in <- max(width_in, 5.8 + max(0, nchar(cluster_label) - 22) * 0.025)
dpi <- as.numeric(st("dpi", 300))
save_all(fig, out_dir, width_in, height_in, dpi)
