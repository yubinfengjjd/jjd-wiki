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
measure_text_in <- function(texts, fontsize = 9.5) {
  segs <- unlist(strsplit(as.character(texts), "\n", fixed = TRUE), use.names = FALSE)
  segs <- segs[nzchar(segs)]
  if (!length(segs)) return(0)
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  max(vapply(segs, function(s) {
    grid::convertWidth(grid::grobWidth(grid::textGrob(s, gp = grid::gpar(fontsize = fontsize))), "in", valueOnly = TRUE)
  }, numeric(1L)))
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
sample_curves_norm <- function(df, err_cols, x_lo, x_hi, y_lo, y_hi) {
  xs <- numeric(); ys <- numeric()
  n <- nrow(df)
  for (cc in err_cols) {
    vx <- (df$tree - x_lo) / (x_hi - x_lo)
    vy <- (df[[cc]] - y_lo) / (y_hi - y_lo)
    if (n >= 2L) {
      for (k in seq_len(n - 1L)) {
        t <- seq(0, 1, length.out = 5L)
        xs <- c(xs, vx[k] + t * (vx[k + 1L] - vx[k]))
        ys <- c(ys, vy[k] + t * (vy[k + 1L] - vy[k]))
      }
    } else {
      xs <- c(xs, vx); ys <- c(ys, vy)
    }
  }
  list(x = xs, y = ys)
}
rects_overlap <- function(a, b) {
  !(a[2] < b[1] || b[2] < a[1] || a[4] < b[3] || b[4] < a[3])
}
corner_rect <- function(pos, w_frac, h_frac) {
  if (pos == "tr") return(c(0.98 - w_frac, 0.99, 0.98 - h_frac, 0.99))
  if (pos == "br") return(c(0.98 - w_frac, 0.99, 0.01, 0.02 + h_frac))
  if (pos == "bl") return(c(0.01, 0.02 + w_frac, 0.01, 0.02 + h_frac))
  if (pos == "tl") return(c(0.01, 0.02 + w_frac, 0.98 - h_frac, 0.99))
  NULL
}
legend_theme <- function(pos) {
  if (pos == "right") return(theme(legend.position = "right"))
  if (pos == "bottom") return(theme(legend.position = "bottom"))
  xy <- list(tr = c(0.98, 0.98), br = c(0.98, 0.02), bl = c(0.02, 0.02), tl = c(0.02, 0.98))[[pos]]
  jd <- list(tr = c(1, 1), br = c(1, 0), bl = c(0, 0), tl = c(0, 1))[[pos]]
  theme(
    legend.position = "inside", legend.position.inside = xy, legend.justification.inside = jd,
    legend.background = element_rect(fill = "white", color = "black", linewidth = 0.35),
    legend.key = element_rect(fill = "white", color = NA)
  )
}

tab <- spec$tables[[1L]]
table_name <- if (!is.null(tab$filename)) tab$filename else paste0(tab$interface, ".csv")
path <- file.path(data_dir, table_name)
if (!file.exists(path)) stop("Missing input table: ", path)

df <- rwiki_read_table(path, required_cols = c("tree", "OOB"))
df$tree <- rwiki_check_int_order(df$tree, "tree", unique = TRUE)
if (any(df$tree < 1)) stop("tree must contain positive integers")
err_cols <- c("OOB", setdiff(names(df), c("tree", "OOB")))
for (cc in err_cols) df[[cc]] <- rwiki_check_prob(df[[cc]], cc)
df <- df[order(df$tree), , drop = FALSE]

long <- do.call(rbind, lapply(err_cols, function(cc) {
  data.frame(tree = df$tree, series = cc, error = df[[cc]], stringsAsFactors = FALSE)
}))
long$series <- factor(long$series, levels = err_cols)
raw_labels <- err_cols
label_wrap <- as.numeric(st("legend_label_wrap", 18))
legend_labels <- wrap_token(raw_labels, label_wrap)
names(legend_labels) <- raw_labels

base_colors <- c("#000000", "#DF536B", "#2CA02C", "#1F78B4", "#984EA3", "#FF7F00", "#8C564B", "#17BECF")
base_types <- c("solid", "dashed", "dotted", "dotdash", "longdash", "twodash")
nser <- length(err_cols)
colors <- if (nser <= length(base_colors)) base_colors[seq_len(nser)] else c(base_colors, hcl.colors(nser - length(base_colors), "Dark 3"))
types <- rep_len(base_types, nser)
linew <- rep_len(c(1.05, rep(0.95, nser - 1L)), nser)
names(colors) <- names(types) <- names(linew) <- err_cols

xr_raw <- range(df$tree, finite = TRUE)
dx_raw <- max(diff(xr_raw), 1)
x_lo <- xr_raw[1] - 0.015 * dx_raw
x_hi <- xr_raw[2] + 0.030 * dx_raw
y_lo <- 0
y_hi <- max(max(long$error, na.rm = TRUE) * 1.08, 0.05)

show_min <- isTRUE(st("show_min_oob", FALSE))
ann_info <- NULL
if (show_min) {
  best <- which.min(df$OOB)
  bx <- df$tree[best]
  ann_txt <- paste0("min OOB @ ", bx)
  bnx <- (bx - x_lo) / (x_hi - x_lo)
  ann_w <- min(0.38, (measure_text_in(ann_txt, fontsize = 9.5) + 0.16) / 5.0)
  ann_h <- 0.085
  ann_cands <- list(
    list(x = bx, y = y_hi * 0.96, hj = 1.05, vj = 1, rect = c(bnx - ann_w - 0.015, bnx - 0.005, 0.96 - ann_h, 0.975)),
    list(x = bx, y = y_hi * 0.96, hj = -0.05, vj = 1, rect = c(bnx + 0.005, bnx + ann_w + 0.015, 0.96 - ann_h, 0.975)),
    list(x = bx, y = y_hi * 0.04, hj = 1.05, vj = 0, rect = c(bnx - ann_w - 0.015, bnx - 0.005, 0.025, 0.04 + ann_h)),
    list(x = bx, y = y_hi * 0.04, hj = -0.05, vj = 0, rect = c(bnx + 0.005, bnx + ann_w + 0.015, 0.025, 0.04 + ann_h))
  )
  ann_cands <- Filter(function(a) a$rect[1] >= 0.015 && a$rect[2] <= 0.985, ann_cands)
  if (!length(ann_cands)) {
    ann_cands <- list(list(x = bx, y = y_hi * 0.96, hj = if (bnx > 0.5) 1.05 else -0.05, vj = 1,
                           rect = c(max(0.01, bnx - ann_w), min(0.99, bnx + ann_w), 0.96 - ann_h, 0.975)))
  }
} else {
  ann_cands <- list()
}

pts <- sample_curves_norm(df, err_cols, x_lo, x_hi, y_lo, y_hi)
leg_lines <- sum(vapply(strsplit(unname(legend_labels), "\n", fixed = TRUE), length, integer(1L)))
leg_w_in <- 0.56 + measure_text_in(legend_labels, fontsize = 9.2) + 0.28
leg_h_in <- leg_lines * 0.23 + 0.26
leg_w_frac <- min(0.58, leg_w_in / 4.95) + 0.03
leg_h_frac <- min(0.68, leg_h_in / 4.35) + 0.03

legend_pos <- tolower(as.character(st("legend_position", "auto")))
if (legend_pos == "auto") {
  if (nser > 6L || max(nchar(raw_labels, type = "chars")) > 28L || leg_w_frac > 0.52 || leg_h_frac > 0.58) {
    legend_pos <- "right"
  } else {
    chosen <- NULL
    for (pos in c("tr", "br", "bl", "tl")) {
      lr <- corner_rect(pos, leg_w_frac, leg_h_frac)
      hit_curve <- any(pts$x >= (lr[1] - 0.02) & pts$x <= (lr[2] + 0.02) & pts$y >= (lr[3] - 0.025) & pts$y <= (lr[4] + 0.025))
      if (hit_curve) next
      if (show_min) {
        best_ann <- NULL
        for (ac in ann_cands) {
          ar <- ac$rect
          hit_a_curve <- any(pts$x >= (ar[1] - 0.01) & pts$x <= (ar[2] + 0.01) & pts$y >= (ar[3] - 0.015) & pts$y <= (ar[4] + 0.015))
          if (!rects_overlap(lr, ar) && !hit_a_curve) { best_ann <- ac; break }
        }
        if (is.null(best_ann)) {
          for (ac in ann_cands) {
            if (!rects_overlap(lr, ac$rect)) { best_ann <- ac; break }
          }
        }
        if (!is.null(best_ann)) { chosen <- pos; ann_info <- best_ann; break }
      } else {
        chosen <- pos; break
      }
    }
    legend_pos <- if (is.null(chosen)) "right" else chosen
  }
}

if (show_min && is.null(ann_info)) {
  lr <- if (legend_pos %in% c("tr", "br", "bl", "tl")) corner_rect(legend_pos, leg_w_frac, leg_h_frac) else NULL
  for (ac in ann_cands) {
    ar <- ac$rect
    hit_c <- any(pts$x >= (ar[1] - 0.01) & pts$x <= (ar[2] + 0.01) & pts$y >= (ar[3] - 0.015) & pts$y <= (ar[4] + 0.015))
    hit_l <- !is.null(lr) && rects_overlap(lr, ar)
    if (!hit_c && !hit_l) { ann_info <- ac; break }
  }
  if (is.null(ann_info)) {
    for (ac in ann_cands) {
      if (is.null(lr) || !rects_overlap(lr, ac$rect)) { ann_info <- ac; break }
    }
  }
  if (is.null(ann_info)) ann_info <- ann_cands[[1L]]
}

width_in <- as.numeric(st("width_in", if (legend_pos == "right") max(7.4, 5.9 + leg_w_in) else 6.2))
height_in <- as.numeric(st("height_in", 5.5))
if (legend_pos == "right") width_in <- max(width_in, 5.9 + leg_w_in)
font_scale <- max(1.0, min(1.22, width_in / 6.2))

p <- ggplot(long, aes(tree, error, color = series, linetype = series, linewidth = series)) +
  geom_line() +
  scale_color_manual(values = colors, labels = legend_labels, drop = FALSE) +
  scale_linetype_manual(values = types, labels = legend_labels, drop = FALSE) +
  scale_linewidth_manual(values = linew, guide = "none") +
  scale_x_continuous(labels = um, limits = c(x_lo, x_hi), expand = c(0, 0)) +
  scale_y_continuous(labels = um, limits = c(y_lo, y_hi), expand = c(0, 0)) +
  labs(title = as.character(st("title", "Random Forest Error Convergence")), x = "Number of Trees", y = "Error", color = NULL, linetype = NULL) +
  theme_bw(base_size = 12.2 * font_scale) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.85),
    panel.grid = element_blank(),
    plot.title = element_text(face = "bold", hjust = 0.5, size = 14.2 * font_scale),
    axis.title = element_text(size = 12.6 * font_scale, color = "black"),
    axis.text = element_text(size = 12.0 * font_scale, color = "black"),
    axis.ticks = element_line(color = "black"),
    legend.title = element_blank(),
    legend.text = element_text(size = 9.2),
    legend.key.width = grid::unit(0.48, "in"),
    plot.margin = margin(8, 12, 8, 8)
  ) +
  legend_theme(legend_pos)

if (show_min) {
  best <- which.min(df$OOB)
  p <- p +
    geom_vline(xintercept = df$tree[best], linetype = "dashed", color = "grey45", linewidth = 0.48) +
    annotate("label", x = ann_info$x, y = ann_info$y, label = paste0("min OOB @ ", df$tree[best]),
             hjust = ann_info$hj, vjust = ann_info$vj, size = 3.25, color = "grey20",
             fill = "white", linewidth = 0, label.padding = grid::unit(0.12, "lines"))
}

dpi <- as.numeric(st("dpi", 300))
save_all(p, out_dir, width_in, height_in, dpi)
