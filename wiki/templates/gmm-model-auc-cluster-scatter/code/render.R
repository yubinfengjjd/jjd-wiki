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
measure_text_in <- function(texts, fontsize = 8.5) {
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
ellipse_from_params <- function(center, cm, cluster, n = 121L) {
  eig <- eigen(cm, symmetric = TRUE)
  tol <- max(eig$values) * 1e-10
  if (!all(is.finite(eig$values)) || min(eig$values) <= tol) {
    return(list(center = data.frame(x = center[1L], y = center[2L], classification = cluster)))
  }
  th <- seq(0, 2 * pi, length.out = n)
  circle <- rbind(cos(th), sin(th))
  trans <- sweep(eig$vectors, 2L, sqrt(eig$values), `*`)
  pts <- t(center + trans %*% circle)
  axes <- do.call(rbind, lapply(seq_len(2L), function(j) {
    v <- eig$vectors[, j] * sqrt(eig$values[j])
    data.frame(x = center[1L] + c(-v[1L], v[1L]), y = center[2L] + c(-v[2L], v[2L]), axis = j)
  }))
  list(
    ellipse = data.frame(x = pts[, 1L], y = pts[, 2L], classification = cluster),
    axes = data.frame(axes, classification = cluster),
    center = data.frame(x = center[1L], y = center[2L], classification = cluster)
  )
}
corner_pick_box <- function(px, py, x_lo, x_hi, y_lo, y_hi, w_frac, h_frac, pref) {
  if (x_hi <= x_lo || y_hi <= y_lo) return("right")
  nx <- (px - x_lo) / (x_hi - x_lo)
  ny <- (py - y_lo) / (y_hi - y_lo)
  r_pad_x <- 0.032
  r_pad_y <- 0.036
  for (pos in pref) {
    rect <- if (pos == "br") {
      c(0.98 - w_frac, 0.99, 0.01, 0.02 + h_frac)
    } else if (pos == "tr") {
      c(0.98 - w_frac, 0.99, 0.98 - h_frac, 0.99)
    } else if (pos == "bl") {
      c(0.01, 0.02 + w_frac, 0.01, 0.02 + h_frac)
    } else {
      c(0.01, 0.02 + w_frac, 0.98 - h_frac, 0.99)
    }
    hit <- any(nx >= (rect[1] - r_pad_x) & nx <= (rect[2] + r_pad_x) &
               ny >= (rect[3] - r_pad_y) & ny <= (rect[4] + r_pad_y))
    if (!hit) return(pos)
  }
  "right"
}
legend_theme <- function(pos) {
  if (pos == "right") return(theme(legend.position = "right"))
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

df <- rwiki_read_table(path, required_cols = c("model_index", "auc", "classification"))
df$model_index <- rwiki_check_int_order(df$model_index, "model_index", unique = TRUE)
if (any(df$model_index < 1)) stop("model_index must contain positive integers")
df$auc <- rwiki_check_prob(df$auc, "auc")
if ("z_model_index" %in% names(df)) df$z_model_index <- rwiki_check_finite_range(df$z_model_index, "z_model_index")
if ("z_auc" %in% names(df)) df$z_auc <- rwiki_check_finite_range(df$z_auc, "z_auc")
if ("uncertainty" %in% names(df)) df$uncertainty <- rwiki_check_prob(df$uncertainty, "uncertainty")
cls_raw <- as.character(df$classification)
if (anyNA(cls_raw) || any(!nzchar(trimws(cls_raw)))) stop("classification is blank or missing")
num_cls <- suppressWarnings(as.numeric(cls_raw))
if (all(!is.na(num_cls))) cls_levels <- as.character(sort(unique(num_cls))) else cls_levels <- sort(unique(cls_raw))
df$classification <- factor(cls_raw, levels = cls_levels)
df <- df[order(df$model_index), , drop = FALSE]

palette_base <- c("#1C79B7", "#F38329", "#2DA248", "#DC403E", "#976BA6", "#8D574C", "#DC4055", "#F38367", "#2DA788")
shape_base <- c(16, 0, 17, 3, 15, 4, 1, 2, 5, 8, 6, 7)
ncl <- length(cls_levels)
colors <- if (ncl <= length(palette_base)) palette_base[seq_len(ncl)] else c(palette_base, hcl.colors(ncl - length(palette_base), "Dark 3"))
shapes <- rep_len(shape_base, ncl)
names(colors) <- names(shapes) <- cls_levels
label_wrap <- as.numeric(st("legend_label_wrap", 18))
legend_labels <- setNames(wrap_token(cls_levels, label_wrap), cls_levels)

# Optional fitted GMM ellipses parameter table (inverse-transformed upstream; zero refitting)
ell_path <- file.path(data_dir, "gmm-cluster-ellipses-table.csv")
use_fitted <- file.exists(ell_path)
legend_title <- "Clusters (Empirical)"
if (use_fitted) {
  ep <- rwiki_read_table(ell_path,
                         required_cols = c("classification", "mean_x", "mean_y", "cov_xx", "cov_xy", "cov_yy"),
                         char_cols = "classification")
  if (anyDuplicated(ep$classification)) stop("gmm-cluster-ellipses-table has duplicate classification rows")
  if (!setequal(ep$classification, cls_levels)) {
    stop(sprintf(
      "gmm-cluster-ellipses-table cluster labels (%s) do not match gmm-model-auc-cluster-table cluster labels (%s); replace or remove gmm-cluster-ellipses-table.csv.",
      paste(sort(ep$classification), collapse = ", "),
      paste(sort(cls_levels), collapse = ", ")
    ))
  }
  for (cc in c("mean_x", "mean_y", "cov_xy")) ep[[cc]] <- rwiki_check_finite_range(ep[[cc]], cc)
  ep$cov_xx <- rwiki_check_finite_range(ep$cov_xx, "cov_xx", min = 0)
  ep$cov_yy <- rwiki_check_finite_range(ep$cov_yy, "cov_yy", min = 0)
  mnames <- if ("model_name" %in% names(ep)) unique(ep$model_name[!is.na(ep$model_name) & nzchar(ep$model_name)]) else character()
  legend_title <- if (length(mnames) == 1L) paste0("GMM Clusters (", mnames, ")") else "GMM Clusters (Fitted)"
  pieces <- lapply(cls_levels, function(cl) {
    idx <- which(ep$classification == cl)
    if (length(idx) == 1L) {
      r <- ep[idx, , drop = FALSE]
      cm <- matrix(c(r$cov_xx, r$cov_xy, r$cov_xy, r$cov_yy), nrow = 2L)
      return(ellipse_from_params(c(r$mean_x, r$mean_y), cm, cl))
    }
    sub <- df[df$classification == cl, , drop = FALSE]
    list(center = data.frame(x = mean(sub$model_index), y = mean(sub$auc), classification = cl))
  })
} else {
  pieces <- lapply(cls_levels, function(cl) {
    sub <- df[df$classification == cl, , drop = FALSE]
    if (nrow(sub) < 3L) {
      return(list(center = data.frame(x = mean(sub$model_index), y = mean(sub$auc), classification = cl)))
    }
    ellipse_from_params(c(mean(sub$model_index), mean(sub$auc)), stats::cov(cbind(sub$model_index, sub$auc)), cl)
  })
}

ellipses <- do.call(rbind, lapply(pieces, function(z) if (!is.null(z$ellipse)) z$ellipse else NULL))
axes <- do.call(rbind, lapply(pieces, function(z) if (!is.null(z$axes)) z$axes else NULL))
centers <- do.call(rbind, lapply(pieces, function(z) z$center))

all_x <- c(df$model_index, if (!is.null(ellipses)) ellipses$x else numeric(), centers$x)
all_y <- c(df$auc, if (!is.null(ellipses)) ellipses$y else numeric(), centers$y)
xr <- range(all_x, finite = TRUE); yr <- range(all_y, finite = TRUE)
dx <- max(diff(xr), 1); dy <- max(diff(yr), 1e-4)
x_lo <- xr[1] - 0.04 * dx; x_hi <- xr[2] + 0.05 * dx
y_lo <- yr[1] - 0.06 * dy; y_hi <- yr[2] + 0.08 * dy

width_base <- as.numeric(st("width_in", 7.0))
height_in <- as.numeric(st("height_in", 6.0))
panel_w_est <- max(4.2, width_base - 1.15)
panel_h_est <- max(3.6, height_in - 1.15)
leg_lines <- sum(vapply(strsplit(unname(legend_labels), "\n", fixed = TRUE), length, integer(1L)))
leg_w_in <- max(measure_text_in(legend_title, fontsize = 9.5), 0.36 + measure_text_in(legend_labels, fontsize = 8.4)) + 0.32
leg_h_in <- 0.34 + leg_lines * 0.24 + 0.24
leg_w_frac <- min(0.62, leg_w_in / panel_w_est) + 0.025
leg_h_frac <- min(0.75, leg_h_in / panel_h_est) + 0.025

legend_pos <- tolower(as.character(st("legend_position", "auto")))
if (legend_pos == "auto") {
  if (ncl > 6L || max(nchar(cls_levels, type = "chars")) > 18L || leg_w_frac > 0.48 || leg_h_frac > 0.56) {
    legend_pos <- "right"
  } else {
    check_x <- c(df$model_index, centers$x)
    check_y <- c(df$auc, centers$y)
    legend_pos <- corner_pick_box(check_x, check_y, x_lo, x_hi, y_lo, y_hi, leg_w_frac, leg_h_frac, c("br", "tr", "bl", "tl"))
  }
}

p <- ggplot(df, aes(model_index, auc, color = classification, shape = classification)) +
  geom_point(size = 2.6, stroke = 0.7) +
  scale_color_manual(values = colors, labels = legend_labels, drop = FALSE) +
  scale_shape_manual(values = shapes, labels = legend_labels, drop = FALSE) +
  scale_x_continuous(labels = um, limits = c(x_lo, x_hi), expand = c(0, 0)) +
  scale_y_continuous(labels = um, limits = c(y_lo, y_hi), expand = c(0, 0)) +
  labs(
    title = as.character(st("title", "GMM Clustering of Candidate Models")),
    x = as.character(st("x_label", "Candidate model index (1:N)")),
    y = as.character(st("y_label", "Pooled OOF AUC")),
    color = legend_title, shape = legend_title
  ) +
  theme_bw(base_size = 10) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.85),
    panel.grid = element_blank(),
    plot.title = element_text(face = "bold", hjust = 0.5),
    axis.ticks = element_line(color = "black"),
    legend.title = element_text(size = 9.0, face = "bold"),
    legend.text = element_text(size = 8.2)
  ) +
  legend_theme(legend_pos)

if (!is.null(ellipses) && nrow(ellipses)) p <- p + geom_path(data = ellipses, aes(x, y, group = classification), inherit.aes = FALSE, color = "#4D4D4D", linewidth = 0.55)
if (!is.null(axes) && nrow(axes)) p <- p + geom_line(data = axes, aes(x, y, group = interaction(classification, axis)), inherit.aes = FALSE, color = "#4D4D4D", linetype = "dashed", linewidth = 0.45)
p <- p + geom_point(data = centers, aes(x, y), inherit.aes = FALSE, shape = 8, size = 3.2, stroke = 1.0, color = "#4D4D4D")

width_in <- width_base
if (legend_pos == "right") width_in <- max(width_in, width_base + max(1.15, leg_w_in + 0.25))
dpi <- as.numeric(st("dpi", 300))
save_all(p, out_dir, width_in, height_in, dpi)
