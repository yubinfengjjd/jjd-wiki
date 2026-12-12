#!/usr/bin/env Rscript
# Template: spatial-perturbation-comm-dualslice (craft_tier: gold)
# Interface: spatial-perturbation-comm-table.csv
#   Required: spot_or_cell_id, perturbation, source_cell_type, target_cell_type,
#             spatial_x, spatial_y, feature_or_lr, baseline_score, perturbed_score, delta_score
#   Optional: p_adj, method_id
# Left dual-slice (Panels A & B): Equal-box spatial Baseline vs zero-centered ΔScore with
#   explicit flip_y guard, fixed units with adaptive margins, deterministic kNN niche boundaries,
#   and zero-count-safe FDR ring highlight.
# Right summary (Panel C): Directed source -> target x feature_or_lr remodeling bubble matrix
#   (pure grouping aggregation, zero inline hypothesis tests).

suppressPackageStartupMessages({
  library(ggplot2)
  library(patchwork)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
  library(grid)
})

parse_bool_flag <- function(val) {
  v <- tolower(trimws(as.character(val)))
  if (v %in% c("true", "t", "1", "yes", "y")) return(TRUE)
  if (v %in% c("false", "f", "0", "no", "n")) return(FALSE)
  stop(sprintf("Invalid boolean value for --flip_y: %s", val))
}

parse_cli <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  res <- list(data = NULL, out = NULL, style = NULL, feature = NULL, flip_y = NULL)
  i <- 1L
  while (i <= length(args)) {
    k <- args[i]
    if (k == "--data"    && i < length(args)) { res$data    <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--out"     && i < length(args)) { res$out     <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--style"   && i < length(args)) { res$style   <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--feature" && i < length(args)) { res$feature <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--flip_y") {
      if (i < length(args) && !startsWith(args[i + 1L], "--")) {
        res$flip_y <- parse_bool_flag(args[i + 1L])
        i <- i + 2L
      } else {
        res$flip_y <- TRUE
        i <- i + 1L
      }
      next
    }
    stop(sprintf("Unknown or incomplete CLI argument: %s", k))
  }
  if (is.null(res$data) || is.null(res$out)) {
    stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>] [--feature <name>] [--flip_y [true|false]]")
  }
  res
}

fmt_minus <- function(x) gsub("-", "\u2212", x, fixed = TRUE)

truncate_label <- function(s, max_chars = 24L) {
  s <- as.character(s)
  ifelse(
    nchar(s) > max_chars,
    paste0(substr(s, 1L, max_chars - 6L), "\u2026", substr(s, nchar(s) - 4L, nchar(s))),
    s
  )
}

fmt_feature_display <- function(s, max_chars = 22L) {
  s <- gsub("_", "\u2013", as.character(s), fixed = TRUE)
  truncate_label(s, max_chars = max_chars)
}

fmt_num_compact <- function(v) {
  if (!is.finite(v)) return("0")
  av <- abs(v)
  digits <- if (av == 0) 2L else if (av < 0.01) 3L else if (av < 1) 2L else 1L
  fmt_minus(formatC(v, format = "f", digits = digits))
}

# Pure deterministic computational geometry: perpendicular bisector boundary segments
# between adjacent spatial spots belonging to different target niches.
compute_niche_boundaries <- function(x, y, niche, max_spots = 1500L) {
  n <- length(x)
  empty_df <- data.frame(x = numeric(0), y = numeric(0), xend = numeric(0), yend = numeric(0))
  if (n < 4L || length(unique(niche)) < 2L || n > max_spots) return(empty_df)

  dx_mat <- outer(x, x, "-")
  dy_mat <- outer(y, y, "-")
  dist_mat <- sqrt(dx_mat^2 + dy_mat^2)
  diag(dist_mat) <- Inf
  nn1 <- apply(dist_mat, 1L, min)
  med_nn <- stats::median(nn1[is.finite(nn1) & nn1 > 0], na.rm = TRUE)
  if (!is.finite(med_nn) || med_nn <= 0) return(empty_df)

  # Include orthogonal & close hex neighbors without bridging across gaps
  adj_thr <- med_nn * 1.18
  idx_pairs <- which(dist_mat <= adj_thr & upper.tri(dist_mat), arr.ind = TRUE)
  if (nrow(idx_pairs) == 0L) return(empty_df)

  diff_mask <- niche[idx_pairs[, 1L]] != niche[idx_pairs[, 2L]]
  idx_pairs <- idx_pairs[diff_mask, , drop = FALSE]
  if (nrow(idx_pairs) == 0L) return(empty_df)

  i1 <- idx_pairs[, 1L]
  i2 <- idx_pairs[, 2L]
  mx <- 0.5 * (x[i1] + x[i2])
  my <- 0.5 * (y[i1] + y[i2])
  vx <- x[i2] - x[i1]
  vy <- y[i2] - y[i1]
  vlen <- sqrt(vx^2 + vy^2)
  vlen[vlen < 1e-12] <- 1.0
  # Perpendicular unit vector, half-segment length = 0.50 * neighbor distance
  px <- -vy / vlen * (0.52 * med_nn)
  py <-  vx / vlen * (0.52 * med_nn)

  data.frame(
    x    = mx - px,
    y    = my - py,
    xend = mx + px,
    yend = my + py
  )
}

# Deterministic interior anchor per niche (avoids landing inside a hole such as Tumor_Core inside CAF_Stroma)
compute_niche_anchors <- function(df_slice) {
  niches <- sort(unique(df_slice$niche_label))
  n_niches <- length(niches)
  if (n_niches == 0L) return(data.frame(niche_label = character(0), ax = numeric(0), ay = numeric(0)))
  if (n_niches == 1L) {
    return(data.frame(
      niche_label = niches[1L],
      ax = stats::median(df_slice$spatial_x),
      ay = stats::median(df_slice$spatial_y),
      stringsAsFactors = FALSE
    ))
  }

  x_span <- max(diff(range(df_slice$spatial_x)), 1e-6)
  y_span <- max(diff(range(df_slice$spatial_y)), 1e-6)
  xn <- (df_slice$spatial_x - min(df_slice$spatial_x)) / x_span
  yn <- (df_slice$spatial_y - min(df_slice$spatial_y)) / y_span

  anchors <- vector("list", n_niches)
  for (k in seq_len(n_niches)) {
    nk <- niches[k]
    in_idx <- which(df_slice$niche_label == nk)
    out_idx <- which(df_slice$niche_label != nk)
    if (length(in_idx) == 1L) {
      best <- in_idx[1L]
    } else {
      # Pick interior spot maximizing distance to foreign niches, tie-broken near upper-left/center cleanly
      min_d_foreign <- vapply(in_idx, function(ii) {
        min((xn[ii] - xn[out_idx])^2 + (yn[ii] - yn[out_idx])^2)
      }, numeric(1))
      # Prefer spots with strong foreign clearance and close to niche's upper-half centroid
      top_thr <- max(min_d_foreign) * 0.85
      cand <- in_idx[min_d_foreign >= top_thr]
      cx <- mean(xn[cand])
      cy <- mean(yn[cand])
      d_cent <- (xn[cand] - cx)^2 + (yn[cand] - cy)^2
      ord <- order(d_cent, df_slice$spot_or_cell_id[cand])
      best <- cand[ord[1L]]
    }
    anchors[[k]] <- data.frame(
      niche_label = nk,
      ax = df_slice$spatial_x[best],
      ay = df_slice$spatial_y[best],
      stringsAsFactors = FALSE
    )
  }
  dplyr::bind_rows(anchors)
}

script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- if (length(script_arg) > 0L) {
  dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1L]), mustWork = FALSE)))
} else {
  getwd()
}

cli <- parse_cli()
spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = TRUE)
defaults <- spec$style
style <- defaults

if (!is.null(cli$style) && nzchar(cli$style)) {
  if (!file.exists(cli$style)) stop(sprintf("Style file not found: %s", cli$style))
  ov <- jsonlite::fromJSON(cli$style, simplifyVector = TRUE)
  if (!is.list(ov)) stop("Style override JSON must be an object.")
  unknown_keys <- setdiff(names(ov), names(defaults))
  if (length(unknown_keys) > 0L) {
    stop(sprintf("Unknown style key(s): %s", paste(unknown_keys, collapse = ", ")))
  }
  for (nm in names(ov)) {
    if (!is.null(ov[[nm]])) style[[nm]] <- ov[[nm]]
  }
}

if (!is.null(cli$feature) && nzchar(cli$feature)) style$feature <- cli$feature
if (!is.null(cli$flip_y)) style$flip_y <- cli$flip_y

width_in      <- as.numeric(style$width_in)
height_in     <- as.numeric(style$height_in)
dpi_val       <- as.integer(style$dpi)
req_feature   <- trimws(as.character(style$feature))
req_pert      <- trimws(as.character(style$perturbation))
flip_y        <- isTRUE(style$flip_y)
fdr_thr       <- as.numeric(style$fdr_threshold)
max_pairs     <- as.integer(style$max_pairs)
max_features  <- as.integer(style$max_features)
spot_size_cfg <- as.numeric(style$spot_size)
show_bounds   <- isTRUE(style$show_niche_boundaries)
show_labels   <- isTRUE(style$show_niche_labels)
font_family   <- as.character(style$font_family)
base_size     <- as.numeric(style$base_size)

if (!is.finite(width_in) || width_in < 7.0 || width_in > 26.0) stop("Invalid width_in.")
if (!is.finite(height_in) || height_in < 3.0 || height_in > 16.0) stop("Invalid height_in.")
if (is.na(dpi_val) || dpi_val < 72L || dpi_val > 1200L) stop("Invalid dpi.")
if (!is.finite(fdr_thr) || fdr_thr <= 0 || fdr_thr >= 1) stop("Invalid fdr_threshold (must be in (0, 1)).")
if (is.na(max_pairs) || max_pairs < 1L || max_pairs > 50L) stop("Invalid max_pairs.")
if (is.na(max_features) || max_features < 1L || max_features > 30L) stop("Invalid max_features.")
if (!is.finite(spot_size_cfg) || spot_size_cfg < 0 || spot_size_cfg > 15) stop("Invalid spot_size.")

csv_path <- file.path(cli$data, "spatial-perturbation-comm-table.csv")
if (!file.exists(csv_path)) {
  stop(sprintf("Required input table not found: %s", basename(csv_path)))
}

df_raw <- as.data.frame(readr::read_csv(csv_path, num_threads = 1L, col_types = cols(.default = col_character()), show_col_types = FALSE, progress = FALSE))
req_cols <- c(
  "spot_or_cell_id", "perturbation", "source_cell_type", "target_cell_type",
  "spatial_x", "spatial_y", "feature_or_lr",
  "baseline_score", "perturbed_score", "delta_score"
)
missing_cols <- setdiff(req_cols, colnames(df_raw))
if (length(missing_cols) > 0L) {
  stop(sprintf("Missing required column(s) in spatial-perturbation-comm-table.csv: %s",
               paste(missing_cols, collapse = ", ")))
}
if (nrow(df_raw) < 1L) stop("Input table is empty (0 rows).")

# Validate raw tokens before any sorting, selection or aggregation.
if ("p_adj" %in% names(df_raw)) {
  token <- trimws(df_raw$p_adj)
  missing <- is.na(token) | token == ""
  value <- suppressWarnings(as.numeric(token))
  decimal <- grepl("^[+-]?([0-9]+[.]?[0-9]*|[.][0-9]+)([Ee][+-]?[0-9]+)?$", token)
  bad <- which(!missing & (!decimal | !is.finite(value) | value < 0 | value > 1))
  if (length(bad)) stop(sprintf("Invalid p_adj at data row %d: expected a finite number in [0,1].", bad[1L]))
  df_raw$p_adj <- replace(value, missing, NA_real_)
}

df <- df_raw %>%
  dplyr::mutate(
    spot_or_cell_id  = trimws(as.character(spot_or_cell_id)),
    perturbation     = trimws(as.character(perturbation)),
    source_cell_type = trimws(as.character(source_cell_type)),
    target_cell_type = trimws(as.character(target_cell_type)),
    spatial_x        = suppressWarnings(as.numeric(spatial_x)),
    spatial_y        = suppressWarnings(as.numeric(spatial_y)),
    feature_or_lr    = trimws(as.character(feature_or_lr)),
    baseline_score   = suppressWarnings(as.numeric(baseline_score)),
    perturbed_score  = suppressWarnings(as.numeric(perturbed_score)),
    delta_score      = suppressWarnings(as.numeric(delta_score)),
    p_adj            = if ("p_adj" %in% colnames(df_raw)) p_adj else NA_real_,
    method_id        = if ("method_id" %in% colnames(df_raw)) trimws(as.character(method_id)) else NA_character_
  )

if (any(!nzchar(df$spot_or_cell_id) | is.na(df$spot_or_cell_id)) ||
    any(!nzchar(df$perturbation) | is.na(df$perturbation)) ||
    any(!nzchar(df$source_cell_type) | is.na(df$source_cell_type)) ||
    any(!nzchar(df$target_cell_type) | is.na(df$target_cell_type)) ||
    any(!nzchar(df$feature_or_lr) | is.na(df$feature_or_lr))) {
  stop("Missing or blank values detected in required categorical columns.")
}

if (any(!is.finite(df$spatial_x)) || any(!is.finite(df$spatial_y)) ||
    any(!is.finite(df$baseline_score)) || any(!is.finite(df$perturbed_score)) ||
    any(!is.finite(df$delta_score))) {
  stop("Non-finite values detected in required numeric columns (spatial_x, spatial_y, baseline_score, perturbed_score, delta_score).")
}

# Deterministic permutation-invariant sorting before selection
df <- df %>%
  dplyr::arrange(perturbation, feature_or_lr, spot_or_cell_id, source_cell_type, target_cell_type)

perts_all <- sort(unique(df$perturbation))
focus_pert <- if (nzchar(req_pert)) {
  if (!req_pert %in% perts_all) {
    stop(sprintf("Requested perturbation '%s' not found. Available: %s",
                 req_pert, paste(perts_all, collapse = ", ")))
  }
  req_pert
} else {
  perts_all[1L]
}

df_p <- df %>% dplyr::filter(perturbation == focus_pert)
if (nrow(df_p) < 1L) stop("No rows available for selected perturbation.")

# Feature ranking (pure deterministic mean absolute delta, lexicographic tie-break)
feat_rank <- df_p %>%
  dplyr::group_by(feature_or_lr) %>%
  dplyr::summarise(
    mean_abs_delta = mean(abs(delta_score)),
    max_abs_delta  = max(abs(delta_score)),
    .groups = "drop"
  ) %>%
  dplyr::arrange(dplyr::desc(mean_abs_delta), dplyr::desc(max_abs_delta), feature_or_lr)

focus_feature <- if (nzchar(req_feature)) {
  if (!req_feature %in% feat_rank$feature_or_lr) {
    stop(sprintf("Requested feature '%s' not found. Available: %s",
                 req_feature, paste(sort(feat_rank$feature_or_lr), collapse = ", ")))
  }
  req_feature
} else {
  feat_rank$feature_or_lr[1L]
}

has_padj <- ("p_adj" %in% colnames(df_raw)) && any(is.finite(df_p$p_adj))
sig_lbl <- sprintf("FDR < %s", format(fdr_thr, trim = TRUE))
ns_lbl  <- "NS"

# Slice data for Panels A & B: aggregate by spot_or_cell_id if multiple pair rows share one spot
df_slice <- df_p %>%
  dplyr::filter(feature_or_lr == focus_feature) %>%
  dplyr::group_by(spot_or_cell_id) %>%
  dplyr::summarise(
    spatial_x        = spatial_x[1L],
    spatial_y        = spatial_y[1L],
    source_cell_type = source_cell_type[1L],
    target_cell_type = target_cell_type[1L],
    baseline_score   = mean(baseline_score),
    perturbed_score  = mean(perturbed_score),
    delta_score      = mean(delta_score),
    p_adj            = if (any(is.finite(p_adj))) min(p_adj, na.rm = TRUE) else NA_real_,
    .groups = "drop"
  ) %>%
  dplyr::arrange(spot_or_cell_id)

n_spots <- nrow(df_slice)
if (n_spots < 1L) stop("No spots found for focus feature.")

# Niche label for spatial boundaries: prefer target_cell_type if >=2 levels, else source_cell_type
niche_col <- if (length(unique(df_slice$target_cell_type)) >= 2L) "target_cell_type" else "source_cell_type"
df_slice$niche_label <- truncate_label(df_slice[[niche_col]], max_chars = 18L)
n_niches <- length(unique(df_slice$niche_label))

# Spatial coordinate bounds & aspect-ratio safety (Iron Law 8A equal-box panels A & B)
x_rng <- range(df_slice$spatial_x)
y_rng <- range(df_slice$spatial_y)
raw_x_span <- diff(x_rng)
raw_y_span <- diff(y_rng)
x_span <- if (raw_x_span > 1e-9) raw_x_span else 2.0
y_span <- if (raw_y_span > 1e-9) raw_y_span else 2.0
aspect_ratio <- y_span / x_span
use_fixed_aspect <- TRUE
# Widen the viewport, never the tissue. Keep edge markers inside both frames.
long_span <- max(raw_x_span, raw_y_span)
if (long_span == 0) long_span <- 2
strip <- min(raw_x_span, raw_y_span) < 0.45 * long_span
pad_x <- max(0.08 * x_span, (0.80 * long_span - raw_x_span) / 2)
pad_y <- max(0.08 * y_span, (0.80 * long_span - raw_y_span) / 2)
x_lim <- x_rng + c(-pad_x, pad_x)
y_lim <- y_rng + c(-pad_y, pad_y)
coord_spatial <- ggplot2::coord_fixed(ratio = 1, xlim = x_lim, ylim = y_lim,
                                      expand = FALSE, clip = "on")

# Adaptive spot diameter scaled cleanly to spot density (Iron Law 12 primitive_geometry_scale)
spot_sz <- if (spot_size_cfg > 0) {
  spot_size_cfg
} else if (strip && n_spots > 36L) {
  min(2.0, 20 / sqrt(n_spots))
} else if (n_spots <= 36L) {
  6.2
} else if (n_spots <= 150L) {
  4.8
} else if (n_spots <= 400L) {
  3.2
} else if (n_spots <= 1000L) {
  2.1
} else {
  1.4
}

# Deterministic niche boundaries & interior labels
niche_segs <- if (show_bounds && n_niches >= 2L) {
  compute_niche_boundaries(df_slice$spatial_x, df_slice$spatial_y, df_slice$niche_label)
} else {
  data.frame(x = numeric(0), y = numeric(0), xend = numeric(0), yend = numeric(0))
}
niche_anchors <- if (show_labels && n_niches >= 2L && n_niches <= 8L) {
  compute_niche_anchors(df_slice)
} else {
  data.frame(niche_label = character(0), ax = numeric(0), ay = numeric(0))
}

# Place labels in the extra margin instead of covering a narrow strip.
if (strip && nrow(niche_anchors)) {
  if (raw_x_span >= raw_y_span) {
    niche_anchors$ay <- y_rng[2] + pad_y * 0.55
  } else {
    niche_anchors$ax <- mean(x_rng) + 0.24 * long_span
  }
}

# Safe scale limits (guard against constant baseline or all-zero delta_score!)
b_min <- min(df_slice$baseline_score)
b_max <- max(df_slice$baseline_score)
if (!is.finite(b_max - b_min) || (b_max - b_min) < 1e-12) {
  b_lim <- c(min(0, b_min), max(b_min + 0.1, b_max + 0.1))
} else {
  b_lim <- c(min(0, b_min), b_max)
}
b_breaks <- seq(b_lim[1L], b_lim[2L], length.out = 3L)
b_labels <- vapply(b_breaks, fmt_num_compact, character(1))

max_abs_d <- max(abs(df_slice$delta_score))
all_zero_delta <- (!is.finite(max_abs_d) || max_abs_d < 1e-12)
vmax_b <- if (all_zero_delta) {
  0.1
} else {
  q99 <- as.numeric(stats::quantile(abs(df_slice$delta_score), probs = 0.99, names = FALSE))
  if (!is.finite(q99) || q99 < 1e-12) max_abs_d else max(q99, max_abs_d * 0.85)
}
df_slice$delta_clamped <- pmax(pmin(df_slice$delta_score, vmax_b), -vmax_b)
d_breaks_b <- c(-vmax_b, 0.0, vmax_b)
d_labels_b <- vapply(d_breaks_b, fmt_num_compact, character(1))

# Shared crisp publication theme for spatial slices
spatial_theme <- function() {
  ggplot2::theme_bw(base_size = base_size, base_family = font_family) +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "#FAFBFD", colour = NA),
      panel.grid        = ggplot2::element_blank(),
      panel.border      = ggplot2::element_rect(colour = "#222222", linewidth = 0.65, fill = NA),
      axis.title        = ggplot2::element_text(colour = "#111111", size = base_size * 0.88, face = "bold"),
      axis.text         = ggplot2::element_text(colour = "#333333", size = base_size * 0.78),
      axis.ticks        = ggplot2::element_line(colour = "#222222", linewidth = 0.45),
      axis.ticks.length = grid::unit(1.4, "mm"),
      plot.title        = ggplot2::element_text(colour = "#111111", size = base_size * 1.04, face = "bold", hjust = 0.5, margin = ggplot2::margin(b = 5)),
      legend.background = ggplot2::element_rect(fill = "white", colour = NA),
      legend.key        = ggplot2::element_rect(fill = "white", colour = NA),
      legend.position   = "bottom",
      legend.direction  = "horizontal",
      legend.box        = "horizontal",
      legend.box.just   = "center",
      legend.justification = "center",
      legend.spacing.x  = grid::unit(0.45, "cm"),
      legend.margin     = ggplot2::margin(t = 2, b = 1, l = 0, r = 0),
      legend.title      = ggplot2::element_text(colour = "#111111", size = base_size * 0.82, face = "bold"),
      legend.text       = ggplot2::element_text(colour = "#222222", size = base_size * 0.78),
      plot.margin       = ggplot2::margin(t = 6, r = 9, b = 4, l = 9)
    )
}

focus_disp <- fmt_feature_display(focus_feature, max_chars = 22L)
pert_disp  <- truncate_label(focus_pert, max_chars = 24L)

# ==============================================================================
# Panel A: Baseline Spatial Activity
# ==============================================================================
p_a <- ggplot2::ggplot(df_slice, ggplot2::aes(x = spatial_x, y = spatial_y)) +
  ggplot2::geom_point(
    ggplot2::aes(fill = baseline_score),
    shape = 21, colour = "#5A626A", stroke = 0.30, size = spot_sz, alpha = 0.96
  )

if (nrow(niche_segs) > 0L) {
  p_a <- p_a +
    ggplot2::geom_segment(
      data = niche_segs,
      ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
      colour = as.character(style$niche_boundary_color),
      linewidth = 0.55, linetype = "dashed", lineend = "round",
      inherit.aes = FALSE
    )
}

# Measure in the active panel viewport on every device. Reserve every spot first.
drawDetails.nicheLabels <- function(x, recording = TRUE) {
  W <- convertWidth(unit(1, "npc"), "mm", TRUE)
  H <- convertHeight(unit(1, "npc"), "mm", TRUE)
  xx <- function(z) W * (z - x_lim[1]) / diff(x_lim)
  yy <- function(z) H * (if (flip_y) y_lim[2] - z else z - y_lim[1]) / diff(y_lim)
  radius <- spot_sz / 2 + 0.65
  occupied <- cbind(xx(df_slice$spatial_x), yy(df_slice$spatial_y), radius, radius)
  for (i in seq_len(nrow(niche_anchors))) {
    a <- niche_anchors[i, ]
    g <- textGrob(a$niche_label, gp = gpar(fontfamily = font_family, fontface = "bold", fontsize = base_size * (if (strip && raw_y_span > raw_x_span) .59 else .70)))
    w <- convertWidth(grobWidth(g), "mm", TRUE) / 2 + .9
    h <- convertHeight(grobHeight(g), "mm", TRUE) / 2 + .9
    if (2*w >= W || 2*h >= H) next
    px <- pmin(W-w, pmax(w, xx(a$ax) + c(0,0,0,1,-1)*(w+radius+.1)))
    py <- pmin(H-h, pmax(h, yy(a$ay) + c(0,1,-1,0,0)*(h+radius+.1)))
    for (j in seq_along(px)) {
      if (any(abs(occupied[,1]-px[j]) < occupied[,3]+w & abs(occupied[,2]-py[j]) < occupied[,4]+h)) next
      grid.draw(editGrob(g, x=unit(px[j], "mm"), y=unit(py[j], "mm")))
      occupied <- rbind(occupied, c(px[j], py[j], w, h))
      break
    }
  }
}
if (nrow(niche_anchors)) p_a <- p_a + ggplot2::annotation_custom(grid::grob(cl = "nicheLabels"))

p_a <- p_a +
  ggplot2::scale_fill_gradientn(
    colours = c(
      as.character(style$base_low_color),
      as.character(style$base_mid_color),
      as.character(style$base_high_color)
    ),
    limits = b_lim,
    breaks = b_breaks,
    labels = b_labels,
    name = "Baseline",
    guide = ggplot2::guide_colorbar(
      direction = "horizontal",
      title.position = "left",
      title.vjust = 0.80,
      barwidth = grid::unit(2.6, "cm"),
      barheight = grid::unit(0.24, "cm"),
      frame.colour = "#111111",
      frame.linewidth = 0.45,
      ticks.colour = "#111111",
      ticks.linewidth = 0.40
    )
  ) +
  ggplot2::scale_x_continuous(breaks = scales::pretty_breaks(n = 4), labels = function(v) fmt_minus(format(v, trim = TRUE))) +
  (if (flip_y) {
    ggplot2::scale_y_reverse(breaks = scales::pretty_breaks(n = 4), labels = function(v) fmt_minus(format(v, trim = TRUE)))
  } else {
    ggplot2::scale_y_continuous(breaks = scales::pretty_breaks(n = 4), labels = function(v) fmt_minus(format(v, trim = TRUE)))
  }) +
  coord_spatial +
  ggplot2::labs(
    title = sprintf("%s: %s", as.character(style$panel_a_title), focus_disp),
    x = "Spatial X",
    y = "Spatial Y"
  ) +
  spatial_theme()

# ==============================================================================
# Panel B: Counterfactual Remodeling (ΔScore = Perturbed - Baseline)
# ==============================================================================
df_b <- df_slice %>%
  dplyr::mutate(
    is_sig     = has_padj & is.finite(p_adj) & (p_adj < fdr_thr),
    sig_status = factor(ifelse(is_sig, sig_lbl, ns_lbl), levels = c(sig_lbl, ns_lbl)),
    sig_stroke = ifelse(is_sig, 1.15, 0.34)
  ) %>%
  dplyr::arrange(is_sig, abs(delta_clamped), spot_or_cell_id)

n_sig_spots <- sum(df_b$is_sig)

p_b <- ggplot2::ggplot(df_b, ggplot2::aes(x = spatial_x, y = spatial_y))

if (has_padj) {
  # Single unified legend-bearing geom_point(show.legend = TRUE) so zero-count categories
  # ALWAYS render their glyph cleanly in ggplot2 3.5+/4.0!
  p_b <- p_b +
    ggplot2::geom_point(
      ggplot2::aes(fill = delta_clamped, colour = sig_status),
      shape = 21, stroke = df_b$sig_stroke, size = spot_sz, alpha = 0.96,
      show.legend = TRUE
    ) +
    ggplot2::scale_colour_manual(
      values = stats::setNames(
        c(as.character(style$sig_ring_color), as.character(style$ns_ring_color)),
        c(sig_lbl, ns_lbl)
      ),
      name = NULL,
      drop = FALSE,
      guide = ggplot2::guide_legend(
        order = 2L,
        nrow = 1L,
        override.aes = list(
          shape = 21,
          fill = "#F2F4F7",
          size = 3.0,
          stroke = c(1.15, 0.35),
          alpha = 1.0
        )
      )
    )
} else {
  p_b <- p_b +
    ggplot2::geom_point(
      ggplot2::aes(fill = delta_clamped),
      shape = 21, colour = as.character(style$ns_ring_color), stroke = 0.30,
      size = spot_sz, alpha = 0.96
    )
}

if (nrow(niche_segs) > 0L) {
  p_b <- p_b +
    ggplot2::geom_segment(
      data = niche_segs,
      ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
      colour = as.character(style$niche_boundary_color),
      linewidth = 0.55, linetype = "dashed", lineend = "round",
      inherit.aes = FALSE
    )
}

p_b <- p_b +
  ggplot2::scale_fill_gradient2(
    low = as.character(style$div_low_color),
    mid = as.character(style$div_mid_color),
    high = as.character(style$div_high_color),
    midpoint = 0.0,
    limits = c(-vmax_b, vmax_b),
    breaks = d_breaks_b,
    labels = d_labels_b,
    name = "\u0394Score",
    guide = ggplot2::guide_colorbar(
      order = 1L,
      direction = "horizontal",
      title.position = "left",
      title.vjust = 0.80,
      barwidth = grid::unit(if (has_padj) 2.0 else 2.6, "cm"),
      barheight = grid::unit(0.24, "cm"),
      frame.colour = "#111111",
      frame.linewidth = 0.45,
      ticks.colour = "#111111",
      ticks.linewidth = 0.40
    )
  ) +
  ggplot2::scale_x_continuous(breaks = scales::pretty_breaks(n = 4), labels = function(v) fmt_minus(format(v, trim = TRUE))) +
  (if (flip_y) {
    ggplot2::scale_y_reverse(breaks = scales::pretty_breaks(n = 4), labels = function(v) fmt_minus(format(v, trim = TRUE)))
  } else {
    ggplot2::scale_y_continuous(breaks = scales::pretty_breaks(n = 4), labels = function(v) fmt_minus(format(v, trim = TRUE)))
  }) +
  coord_spatial +
  ggplot2::labs(
    title = sprintf("%s: %s", as.character(style$panel_b_title), pert_disp),
    x = "Spatial X",
    y = "Spatial Y"
  ) +
  spatial_theme()

# ==============================================================================
# Panel C: Directed Cell-Cell x L-R Communication Remodeling Matrix
#   Pure grouping aggregation (mean delta_score, min upstream p_adj) — ZERO inline stat tests
# ==============================================================================
df_comm <- df_p %>%
  dplyr::mutate(
    pair_raw = paste0(source_cell_type, " \u2192 ", target_cell_type)
  ) %>%
  dplyr::group_by(pair_raw, source_cell_type, target_cell_type, feature_or_lr) %>%
  dplyr::summarise(
    n_spots       = dplyr::n(),
    mean_baseline = mean(baseline_score),
    mean_delta    = mean(delta_score),
    min_padj      = if (any(is.finite(p_adj))) min(p_adj, na.rm = TRUE) else NA_real_,
    n_sig         = if (has_padj) sum(is.finite(p_adj) & (p_adj < fdr_thr)) else 0L,
    .groups = "drop"
  ) %>%
  dplyr::mutate(
    abs_mean_delta = abs(mean_delta),
    is_sig_pair    = has_padj & is.finite(min_padj) & (min_padj < fdr_thr)
  )

# Deterministic top-K selection for pairs and features (always retaining focus_feature)
pair_order_df <- df_comm %>%
  dplyr::group_by(pair_raw) %>%
  dplyr::summarise(max_abs = max(abs_mean_delta), mean_abs = mean(abs_mean_delta), .groups = "drop") %>%
  dplyr::arrange(dplyr::desc(max_abs), dplyr::desc(mean_abs), pair_raw)

keep_pairs <- utils::head(pair_order_df$pair_raw, max_pairs)

feat_order_df <- df_comm %>%
  dplyr::group_by(feature_or_lr) %>%
  dplyr::summarise(max_abs = max(abs_mean_delta), mean_abs = mean(abs_mean_delta), .groups = "drop") %>%
  dplyr::mutate(is_focus = (feature_or_lr == focus_feature)) %>%
  dplyr::arrange(dplyr::desc(is_focus), dplyr::desc(max_abs), dplyr::desc(mean_abs), feature_or_lr)

keep_feats <- utils::head(feat_order_df$feature_or_lr, max_features)

df_c <- df_comm %>%
  dplyr::filter(pair_raw %in% keep_pairs, feature_or_lr %in% keep_feats)

# Collision-safe display labels
pair_disp_map <- stats::setNames(
  make.unique(vapply(keep_pairs, function(s) {
    parts <- strsplit(s, " \u2192 ", fixed = TRUE)[[1L]]
    paste0(truncate_label(parts[1L], 14L), " \u2192 ", truncate_label(parts[2L], 14L))
  }, character(1)), sep = "#"),
  keep_pairs
)
feat_disp_map <- stats::setNames(
  make.unique(vapply(keep_feats, fmt_feature_display, character(1), max_chars = 18L), sep = "#"),
  keep_feats
)

# Y-axis: strongest pair at TOP (reverse factor order for ggplot2 y-axis)
pair_levels_y <- rev(unname(pair_disp_map[keep_pairs]))
feat_levels_x <- unname(feat_disp_map[keep_feats])

df_c <- df_c %>%
  dplyr::mutate(
    pair_disp  = factor(unname(pair_disp_map[pair_raw]), levels = pair_levels_y),
    feat_disp  = factor(unname(feat_disp_map[feature_or_lr]), levels = feat_levels_x),
    sig_status = factor(ifelse(is_sig_pair, sig_lbl, ns_lbl), levels = c(sig_lbl, ns_lbl)),
    dot_stroke = ifelse(is_sig_pair, 1.10, 0.35)
  )

max_abs_c <- max(df_c$abs_mean_delta)
all_zero_c <- (!is.finite(max_abs_c) || max_abs_c < 1e-12)
vmax_c <- if (all_zero_c) 0.1 else max_abs_c
df_c$mean_delta_clamped <- pmax(pmin(df_c$mean_delta, vmax_c), -vmax_c)
df_c$size_metric <- df_c$abs_mean_delta
df_c$star_lbl <- ifelse(df_c$is_sig_pair, "*", "")
df_c$star_col <- ifelse(abs(df_c$mean_delta_clamped) > 0.64 * vmax_c, "white", "#111111")

d_breaks_c <- c(-vmax_c, 0.0, vmax_c)
d_labels_c <- vapply(d_breaks_c, fmt_num_compact, character(1))
size_breaks_c <- if (all_zero_c) c(0.0, 0.05, 0.1) else c(0.0, 0.5 * vmax_c, vmax_c)
size_labels_c <- vapply(size_breaks_c, fmt_num_compact, character(1))

n_pairs_c <- length(pair_levels_y)
n_feats_c <- length(feat_levels_x)
focus_x_idx <- match(unname(feat_disp_map[focus_feature]), feat_levels_x)

# Size range adapts cleanly to matrix dimensions
dot_min_sz <- if (n_pairs_c <= 2L && n_feats_c <= 2L) 5.5 else 3.0
dot_max_sz <- if (n_pairs_c <= 2L && n_feats_c <= 2L) 10.5 else if (n_pairs_c <= 6L && n_feats_c <= 5L) 9.2 else 7.4

p_c <- ggplot2::ggplot(df_c, ggplot2::aes(x = feat_disp, y = pair_disp))

# Subtle warm vertical highlight strip behind focus_feature column linking Panel C to Panels A & B
if (is.finite(focus_x_idx) && n_feats_c >= 2L) {
  p_c <- p_c +
    ggplot2::annotate(
      "rect",
      xmin = focus_x_idx - 0.46, xmax = focus_x_idx + 0.46,
      ymin = 0.52, ymax = n_pairs_c + 0.48,
      fill = "#FFF7E8", colour = "#E2C78E", linewidth = 0.35
    )
}

if (has_padj) {
  p_c <- p_c +
    ggplot2::geom_point(
      ggplot2::aes(fill = mean_delta_clamped, size = size_metric, colour = sig_status),
      shape = 21, stroke = df_c$dot_stroke, alpha = 0.96, show.legend = TRUE
    ) +
    ggplot2::scale_colour_manual(
      values = stats::setNames(
        c(as.character(style$sig_ring_color), as.character(style$ns_ring_color)),
        c(sig_lbl, ns_lbl)
      ),
      name = NULL, breaks = sig_lbl,
      labels = sprintf("At least one spot with upstream p_adj < %s\nper cell pair \u00d7 feature (not a test of the mean)", format(fdr_thr, trim = TRUE)),
      guide = ggplot2::guide_legend(position = "top", order = 3L,
        override.aes = list(shape = 8, size = 2.5, stroke = .7, colour = "#111111")),
      drop = FALSE
    )
} else {
  p_c <- p_c +
    ggplot2::geom_point(
      ggplot2::aes(fill = mean_delta_clamped, size = size_metric),
      shape = 21, colour = as.character(style$ns_ring_color), stroke = 0.35,
      alpha = 0.96, show.legend = TRUE
    )
}

# Crisp significance asterisk inside significant bubbles (pure upstream p_adj readout)
if (any(df_c$is_sig_pair)) {
  p_c <- p_c +
    ggplot2::geom_text(
      data = df_c %>% dplyr::filter(is_sig_pair),
      ggplot2::aes(label = star_lbl),
      colour = df_c$star_col[df_c$is_sig_pair],
      fontface = "bold", size = base_size * 0.42, vjust = 0.72,
      show.legend = FALSE
    )
}

# Explicit numeric value label for minimal 1x1 or 1-column matrices so layout never looks sparse
if (nrow(df_c) <= 4L) {
  p_c <- p_c +
    ggplot2::geom_text(
      ggplot2::aes(label = paste0("\u0394=", vapply(mean_delta, fmt_num_compact, character(1)))),
      nudge_y = 0.24, colour = "#111111", fontface = "bold",
      size = base_size * 0.27, family = font_family, show.legend = FALSE
    )
}

p_c <- p_c +
  ggplot2::scale_fill_gradient2(
    low = as.character(style$div_low_color),
    mid = as.character(style$div_mid_color),
    high = as.character(style$div_high_color),
    midpoint = 0.0,
    limits = c(-vmax_c, vmax_c),
    breaks = d_breaks_c,
    labels = d_labels_c,
    name = "Mean \u0394",
    guide = ggplot2::guide_colorbar(
      order = 1L,
      direction = "horizontal",
      title.position = "left",
      title.vjust = 0.80,
      barwidth = grid::unit(1.85, "cm"),
      barheight = grid::unit(0.24, "cm"),
      frame.colour = "#111111",
      frame.linewidth = 0.45,
      ticks.colour = "#111111",
      ticks.linewidth = 0.40
    )
  ) +
  ggplot2::scale_size_continuous(
    limits = c(0.0, vmax_c),
    range = c(dot_min_sz, dot_max_sz),
    breaks = size_breaks_c,
    labels = size_labels_c,
    name = "|Mean \u0394|",
    guide = ggplot2::guide_legend(
      order = 2L,
      direction = "horizontal",
      nrow = 1L,
      title.position = "left",
      override.aes = list(shape = 21, fill = "#D8E0E8", colour = "#333333", stroke = 0.45)
    )
  ) +
  ggplot2::scale_x_discrete(expand = ggplot2::expansion(add = 0.62)) +
  ggplot2::scale_y_discrete(expand = ggplot2::expansion(add = 0.62)) +
  ggplot2::labs(
    title = as.character(style$panel_c_title),
    x = NULL,
    y = NULL
  ) +
  ggplot2::theme_bw(base_size = base_size, base_family = font_family) +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.grid.major  = ggplot2::element_line(colour = "#EAEFF3", linewidth = 0.40),
    panel.grid.minor  = ggplot2::element_blank(),
    panel.border      = ggplot2::element_rect(colour = "#222222", linewidth = 0.65, fill = NA),
    axis.text.x       = ggplot2::element_text(
      colour = "#111111", size = base_size * 0.80,
      face = if (n_feats_c >= 1L) "bold" else "plain",
      angle = if (n_feats_c >= 3L) 28 else 0,
      hjust = if (n_feats_c >= 3L) 1 else 0.5,
      vjust = 1
    ),
    axis.text.y       = ggplot2::element_text(colour = "#111111", size = base_size * 0.80, face = "plain"),
    axis.ticks        = ggplot2::element_line(colour = "#222222", linewidth = 0.45),
    axis.ticks.length = grid::unit(1.4, "mm"),
    plot.title        = ggplot2::element_text(colour = "#111111", size = base_size * 1.04, face = "bold", hjust = 0.5, margin = ggplot2::margin(b = 5)),
    legend.background = ggplot2::element_rect(fill = "white", colour = NA),
    legend.key        = ggplot2::element_rect(fill = "white", colour = NA),
    legend.position   = "bottom",
    legend.direction  = "horizontal",
    legend.box        = "horizontal",
    legend.box.just   = "center",
    legend.justification = "center",
    legend.spacing.x  = grid::unit(0.68, "cm"),
    legend.margin     = ggplot2::margin(t = 2, b = 1, l = 0, r = 0),
    legend.title      = ggplot2::element_text(colour = "#111111", size = base_size * 0.80, face = "bold"),
    legend.text       = ggplot2::element_text(colour = "#222222", size = base_size * 0.75),
    plot.margin       = ggplot2::margin(t = 6, r = 8, b = 4, l = 8)
  )

# ==============================================================================
# Composite 3-panel layout (A | B | C)
# ==============================================================================
combined <- (p_a | p_b | p_c) +
  patchwork::plot_layout(widths = c(1.0, 1.0, 1.38)) +
  patchwork::plot_annotation(
    title = if (nzchar(as.character(style$title))) as.character(style$title) else NULL,
    tag_levels = "A",
    theme = ggplot2::theme(
      plot.title = ggplot2::element_text(
        face = "bold", size = base_size * 1.18, colour = "#111111",
        hjust = 0, family = font_family, margin = ggplot2::margin(b = 4)
      ),
      plot.tag = ggplot2::element_text(
        face = "bold", size = base_size * 1.24, colour = "#111111", family = font_family
      ),
      plot.margin = ggplot2::margin(t = 6, r = 8, b = 6, l = 6)
    )
  )

dir.create(cli$out, recursive = TRUE, showWarnings = FALSE)
png_path <- file.path(cli$out, "figure.png")
pdf_path <- file.path(cli$out, "figure.pdf")
svg_path <- file.path(cli$out, "figure.svg")

ggplot2::ggsave(png_path, plot = combined, width = width_in, height = height_in, dpi = dpi_val, bg = "white")
grDevices::cairo_pdf(pdf_path, width = width_in, height = height_in, bg = "white")
print(combined)
grDevices::dev.off()

if (requireNamespace("svglite", quietly = TRUE)) {
  svglite::svglite(svg_path, width = width_in, height = height_in, bg = "white")
  print(combined)
  grDevices::dev.off()
} else {
  grDevices::svg(svg_path, width = width_in, height = height_in, bg = "white")
  print(combined)
  grDevices::dev.off()
}

# Zero absolute paths / drive letters in params_used.json
method_vals <- sort(unique(df_p$method_id[!is.na(df_p$method_id) & nzchar(df_p$method_id)]))
params_used <- list(
  template_id = "spatial-perturbation-comm-dualslice",
  interface = "spatial-perturbation-comm-table",
  input_file = basename(csv_path),
  focus_perturbation = focus_pert,
  focus_feature = focus_feature,
  method_id = if (length(method_vals) > 0L) method_vals[1L] else NULL,
  n_rows_perturbation = nrow(df_p),
  n_spots = n_spots,
  n_features_total = nrow(feat_rank),
  features_displayed = keep_feats,
  n_pairs_total = nrow(pair_order_df),
  pairs_displayed = gsub(" \u2192 ", " -> ", keep_pairs, fixed = TRUE),
  niche_column = niche_col,
  n_niches = n_niches,
  has_padj = has_padj,
  fdr_threshold = fdr_thr,
  n_sig_spots = n_sig_spots,
  n_sig_pairs = sum(df_c$is_sig_pair),
  all_zero_delta = all_zero_delta,
  flip_y = flip_y,
  aspect_ratio = round(aspect_ratio, 5),
  use_fixed_aspect = use_fixed_aspect,
  equal_box_xlim = round(x_lim, 5),
  equal_box_ylim = round(y_lim, 5),
  baseline_limits = round(b_lim, 6),
  delta_symmetric_limit_slice = round(vmax_b, 6),
  delta_symmetric_limit_matrix = round(vmax_c, 6),
  delta_midpoint = 0.0,
  spot_size_effective = round(spot_sz, 3),
  style_effective = style
)
jsonlite::write_json(
  params_used,
  path = file.path(cli$out, "params_used.json"),
  auto_unbox = TRUE,
  pretty = TRUE,
  null = "null"
)
