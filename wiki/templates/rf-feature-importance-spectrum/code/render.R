#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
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

df <- rwiki_read_table(path, required_cols = c("feature", "importance"), char_cols = "feature")
if (anyDuplicated(df$feature)) stop("feature must be unique")
df$importance <- rwiki_check_finite_range(df$importance, "importance")
if ("rank" %in% names(df)) df$rank <- rwiki_check_int_order(df$rank, "rank")
if ("metric" %in% names(df) && length(unique(df$metric)) != 1L) stop("metric column must contain one unique metric name")
metric_label <- as.character(st("metric_label", if ("metric" %in% names(df)) unique(df$metric)[1L] else "Importance"))
if (!nzchar(metric_label)) metric_label <- "Importance"

df <- df[order(df$importance, df$feature), , drop = FALSE]
df$x <- seq_len(nrow(df))
max_imp <- max(df$importance)
min_imp <- min(df$importance)
tol <- max(1e-12, abs(max_imp) * 1e-12)
top <- abs(df$importance - max_imp) <= tol
df$fill_group <- ifelse(top, "Most Important Feature", "Other Features")
df$fill_group <- factor(df$fill_group, levels = c("Most Important Feature", "Other Features"))

n <- nrow(df)
lo_data <- min(0, min_imp)
hi_data <- max(0, max_imp)
span <- hi_data - lo_data
if (!is.finite(span) || span <= 0) span <- max(1, abs(max_imp), abs(min_imp))

wrap_width <- as.numeric(st("feature_wrap", 24))
top_features <- df$feature[top]
top_text <- paste(wrap_token(top_features, wrap_width), collapse = ", ")
if (length(top_features) > 1L) top_text <- paste0(length(top_features), " tied features\n", top_text)
annotation_body <- paste0("Most Important Feature:\n", top_text)
annotation_lines <- length(unlist(strsplit(annotation_body, "\n", fixed = TRUE)))

headroom_frac <- max(as.numeric(st("headroom", 0.34)), 0.28 + 0.08 * annotation_lines)
if (max_imp < 0) headroom_frac <- max(headroom_frac, 0.44 + 0.08 * annotation_lines)
lo <- if (min_imp < 0) lo_data - span * 0.05 else 0
hi <- hi_data + span * headroom_frac

x_top <- max(df$x[top])
ann_frac <- as.numeric(st("annotation_x_fraction", 0.58))
x_text <- if (n <= 4L) {
  1 + max(0, n - 1) * 0.62
} else {
  max(1 + 0.30 * (n - 1), n * ann_frac)
}
y_bar_top <- max(0, max_imp)
y_arrow_tip <- y_bar_top + span * 0.022
y_bend <- y_bar_top + span * 0.11
y_text <- y_bar_top + span * 0.21

show_x <- n <= as.numeric(st("max_x_labels", 20))
x_labels <- wrap_token(df$feature, as.numeric(st("x_label_wrap", 12)))
x_exp <- if (n <= 6L) expansion(mult = c(0.08, 0.12)) else expansion(mult = c(0.008, 0.016))

p <- ggplot(df, aes(x, importance, fill = fill_group)) +
  geom_col(color = "#111111", linewidth = 0.3, width = 0.82) +
  scale_fill_manual(values = c("Most Important Feature" = "#FF7F00", "Other Features" = "#1F78B4"), drop = FALSE) +
  scale_x_continuous(breaks = if (show_x) df$x else NULL, labels = if (show_x) x_labels else NULL, expand = x_exp) +
  scale_y_continuous(labels = um, limits = c(lo, hi), expand = expansion(mult = c(0.02, 0.02))) +
  labs(
    title = as.character(st("title", "Feature Importance Ranking\n(Random Forest)")),
    x = "Features (Ordered by Increasing Importance)", y = metric_label, fill = NULL
  ) +
  theme_bw(base_size = 13) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 1.2),
    panel.grid.major.y = element_line(color = "grey90", linetype = "dashed", linewidth = 0.45),
    panel.grid.major.x = element_blank(),
    panel.grid.minor = element_blank(),
    plot.title = element_text(face = "bold", hjust = 0.5, size = 16, lineheight = 1.05),
    axis.title = element_text(size = 14, color = "black"),
    axis.text.y = element_text(size = 12, color = "black"),
    axis.text.x = if (show_x) element_text(angle = 45, hjust = 1, size = 10.5, color = "black") else element_blank(),
    axis.ticks.x = if (show_x) element_line(color = "black") else element_blank(),
    axis.ticks = element_line(color = "black"),
    legend.position = "inside", legend.position.inside = c(0.018, 0.982), legend.justification.inside = c(0, 1),
    legend.background = element_rect(fill = "white", color = "black", linewidth = 0.35),
    legend.key = element_rect(fill = "white", color = NA),
    legend.text = element_text(size = 10.5)
  )
if (min_imp < 0) p <- p + geom_hline(yintercept = 0, color = "black", linewidth = 0.70)

p <- p +
  annotate("segment", x = x_text, xend = x_top, y = y_text - span * 0.015, yend = y_bend,
           color = "#4D4D4D", linetype = "dashed", linewidth = 0.65) +
  annotate("segment", x = x_top, xend = x_top, y = y_bend, yend = y_arrow_tip,
           color = "#4D4D4D", linetype = "solid", linewidth = 0.65,
           arrow = grid::arrow(length = grid::unit(0.11, "inches"), type = "closed")) +
  annotate("text", x = x_text, y = y_text, label = annotation_body, fontface = "bold",
           size = 3.8, lineheight = 0.96, hjust = 0.5, vjust = 0)

width_in <- as.numeric(st("width_in", 12.0))
height_in <- as.numeric(st("height_in", 6.7))
max_lab <- max(nchar(x_labels, type = "chars"))
if (show_x) width_in <- max(width_in, 3.5 + n * 0.16 + max_lab * 0.025)
width_in <- width_in + max(0, max(nchar(top_features, type = "chars")) - wrap_width) * 0.025
dpi <- as.numeric(st("dpi", 300))
save_all(p, out_dir, width_in, height_in, dpi)
