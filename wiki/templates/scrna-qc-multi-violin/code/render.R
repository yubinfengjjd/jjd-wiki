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
stv <- function(nm, default) as.vector(unlist(st(nm, default), use.names = FALSE))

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
      if (nchar(cand, type = "chars") <= width) {
        cur <- cand
      } else {
        if (nzchar(cur)) lines <- c(lines, cur)
        cur <- sub("^\\s+", "", z)
      }
    }
    if (nzchar(cur)) lines <- c(lines, cur)
    paste(lines, collapse = "\n")
  }, character(1L))
}
max_lines <- function(x) max(vapply(strsplit(as.character(x), "\n", fixed = TRUE), length, integer(1L)))
measure_text_in <- function(texts, fontsize = 11, fontface = "bold") {
  segs <- unlist(strsplit(as.character(texts), "\n", fixed = TRUE), use.names = FALSE)
  segs <- segs[nzchar(segs)]
  if (!length(segs)) return(0)
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  max(vapply(segs, function(s) {
    grid::convertWidth(grid::grobWidth(grid::textGrob(s, gp = grid::gpar(fontsize = fontsize, fontface = fontface))), "in", valueOnly = TRUE)
  }, numeric(1L)))
}

tab <- spec$tables[[1L]]
table_name <- if (!is.null(tab$filename)) tab$filename else paste0(tab$interface, ".csv")
path <- file.path(data_dir, table_name)
if (!file.exists(path)) stop("Missing input table: ", path)

metrics <- unique(as.character(stv("metrics", c("nFeature_RNA", "nCount_RNA", "percent.mt"))))
if (length(metrics) < 1L || length(metrics) > 6L) stop("style.metrics must select 1 to 6 numeric QC columns")
df <- rwiki_read_table(path, required_cols = c("group", metrics), char_cols = "group")
if ("cell_id" %in% names(df) && anyDuplicated(df$cell_id)) stop("cell_id must be unique when present")

group_levels <- stv("group_levels", unique(df$group))
group_levels <- as.character(group_levels)
missing_groups <- setdiff(unique(df$group), group_levels)
if (length(missing_groups)) group_levels <- c(group_levels, missing_groups)
df$group <- factor(df$group, levels = group_levels)
if (anyNA(df$group)) stop("group contains values absent from style.group_levels")
label_wrap <- as.numeric(st("label_wrap", 16))
raw_label_width <- max(nchar(levels(df$group), type = "chars"))
x_labels <- wrap_token(levels(df$group), label_wrap)
line_count <- max_lines(x_labels)

base_palette <- c("#71AD96", "#71B89B", "#71BDA0", "#6A9A8F", "#647F7E", "#5D5C84", "#66668F", "#6F6F9B", "#4D7EA8", "#8A6D9E", "#4A908A", "#7A8999")
ng <- length(levels(df$group))
palette <- if (ng <= length(base_palette)) base_palette[seq_len(ng)] else c(base_palette, hcl.colors(ng - length(base_palette), "Dark 3"))
names(palette) <- levels(df$group)
show_points <- isTRUE(st("show_points", FALSE))
cutoffs <- st("cutoffs", list())
x_label <- as.character(st("x_label", "Identity"))
pt_size <- as.numeric(st("point_size", 0.45))

width_in <- as.numeric(st("width_in", 12.0))
width_in <- max(width_in, 2.15 * length(metrics) + 0.22 * ng, length(metrics) * ng * if (raw_label_width > 18) 0.96 else 0.45)
panel_w <- width_in / length(metrics)
metric_wrap <- as.integer(st("metric_wrap", max(14L, min(26L, floor((panel_w - 0.55) / 0.095)))))
metric_titles <- wrap_token(metrics, metric_wrap)
title_w_in <- measure_text_in(metric_titles, fontsize = 11, fontface = "bold")
if (title_w_in + 0.65 > panel_w) {
  metric_wrap <- max(12L, floor((panel_w - 0.65) / 0.105))
  metric_titles <- wrap_token(metrics, metric_wrap)
  title_w_in <- measure_text_in(metric_titles, fontsize = 11, fontface = "bold")
  width_in <- max(width_in, length(metrics) * (title_w_in + 0.85))
}
title_lines <- max_lines(metric_titles)

plots <- vector("list", length(metrics))
for (i in seq_along(metrics)) {
  metric <- metrics[i]
  value <- rwiki_check_finite_range(df[[metric]], metric, min = 0)
  dd <- data.frame(group = df$group, value = value)
  ok <- rep(FALSE, nrow(dd))
  for (lev in levels(dd$group)) {
    idx <- which(dd$group == lev)
    z <- dd$value[idx]
    ok[idx] <- length(z) >= 2L && diff(range(z)) > 0
  }
  p <- ggplot(dd, aes(x = group, y = value, fill = group))
  if (any(ok)) {
    p <- p + geom_violin(data = dd[ok, , drop = FALSE], trim = TRUE, scale = "width", color = "#222222", linewidth = 0.45, na.rm = TRUE)
  }
  if (any(!ok)) {
    z <- dd[!ok, , drop = FALSE]
    z$x <- as.numeric(z$group)
    z <- aggregate(value ~ group + x, data = z, FUN = mean)
    p <- p + geom_segment(data = z, aes(x = x - 0.35, xend = x + 0.35, y = value, yend = value), inherit.aes = FALSE, color = "#222222", linewidth = 0.5)
  }
  if (show_points) p <- p + geom_point(position = position_jitter(width = 0.12, height = 0, seed = 385), size = pt_size, alpha = 0.22, color = "#222222")
  cuts <- if (!is.null(cutoffs[[metric]])) as.numeric(unlist(cutoffs[[metric]], use.names = FALSE)) else numeric()
  for (ct in cuts[is.finite(cuts)]) p <- p + geom_hline(yintercept = ct, color = "#D62728", linetype = "dashed", linewidth = 0.55)
  p <- p + scale_fill_manual(values = palette, drop = FALSE) +
    scale_x_discrete(limits = levels(dd$group), labels = x_labels, drop = FALSE) +
    scale_y_continuous(labels = um) +
    labs(title = metric_titles[i], x = x_label, y = NULL) +
    theme_classic(base_size = 10) +
    theme(
      legend.position = "none",
      plot.title = element_text(face = "bold", hjust = 0.5, size = 11, lineheight = 1.05),
      axis.line = element_line(color = "black", linewidth = 0.55),
      axis.ticks = element_line(color = "black"),
      axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = if (raw_label_width > 18) 7.0 else 7.6, lineheight = 0.84),
      axis.title.x = element_text(margin = margin(t = 6)),
      plot.margin = margin(8, 12, 6, 10)
    )
  plots[[i]] <- p
}

height_in <- as.numeric(st("height_in", 5.8))
height_in <- max(height_in, 4.9 + 0.46 * line_count + 0.22 * (title_lines - 1L))
dpi <- as.numeric(st("dpi", 300))
fig <- wrap_plots(plots, nrow = 1L)

dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
grDevices::png(file.path(out_dir, "figure.png"), width = width_in, height = height_in, units = "in", res = dpi, bg = "white")
print(fig); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = width_in, height = height_in, bg = "white")
print(fig); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = width_in, height = height_in, bg = "white")
print(fig); grDevices::dev.off()
