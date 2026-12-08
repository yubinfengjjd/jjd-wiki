#!/usr/bin/env Rscript
# Template: perturbation-fate-vector-triptych (craft_tier: gold)
# Interface: perturbation-vector-field-table.csv
#   Required: cell_id, perturbation, cell_type, embed_1, embed_2, delta_1, delta_2
#   Optional: pseudotime, inner_product, fate_prob_delta, method_id
# Native tidydr::theme_dr() short corner L-axes + Iron Law 8A equal-box triptych +
# Iron Law 8B zero-centered (0.0) diverging colorbar centered on Panel C body.

suppressPackageStartupMessages({
  library(ggplot2)
  library(ggrepel)
  library(tidydr)
  library(patchwork)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
  library(grid)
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
    stop(sprintf("Unknown or incomplete CLI argument: %s", k))
  }
  if (is.null(res$data) || is.null(res$out)) {
    stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
  }
  res
}

fmt_minus <- function(x) gsub("-", "\u2212", x, fixed = TRUE)

truncate_label <- function(s, max_chars = 22L) {
  s <- as.character(s)
  ifelse(
    nchar(s) > max_chars,
    paste0(substr(s, 1L, max_chars - 7L), "\u2026", substr(s, nchar(s) - 5L, nchar(s))),
    s
  )
}

recycle_pal <- function(pal, n) {
  pal <- as.character(pal)
  if (length(pal) >= n) return(pal[seq_len(n)])
  grDevices::colorRampPalette(pal)(n)
}

# Deterministic Gaussian-kernel grid smoother for vector fields (pure geometric visualization)
smooth_vector_grid <- function(x, y, vx, vy, x_lim, y_lim, grid_n = 14L, arrow_scale = 0.92, use_fixed_aspect = TRUE) {
  x_span <- max(diff(x_lim), 1e-6)
  y_span <- max(diff(y_lim), 1e-6)
  gx <- seq(x_lim[1L] + 0.06 * x_span, x_lim[2L] - 0.06 * x_span, length.out = grid_n)
  gy <- seq(y_lim[1L] + 0.08 * y_span, y_lim[2L] - 0.06 * y_span, length.out = grid_n)
  step_x <- if (grid_n > 1L) diff(gx)[1L] else x_span * 0.1
  step_y <- if (grid_n > 1L) diff(gy)[1L] else y_span * 0.1
  sigma_x <- step_x * 0.72
  sigma_y <- step_y * 0.72

  grid_df <- expand.grid(gx = gx, gy = gy)
  n_g <- nrow(grid_df)
  out_vx <- numeric(n_g)
  out_vy <- numeric(n_g)
  dens   <- numeric(n_g)
  min_d_norm <- numeric(n_g)

  for (idx in seq_len(n_g)) {
    dx_n <- (x - grid_df$gx[idx]) / sigma_x
    dy_n <- (y - grid_df$gy[idx]) / sigma_y
    d2 <- dx_n^2 + dy_n^2
    min_d_norm[idx] <- sqrt(min(d2))
    w <- exp(-0.5 * d2)
    w_sum <- sum(w)
    dens[idx] <- w_sum
    if (w_sum > 1e-9) {
      out_vx[idx] <- sum(w * vx) / w_sum
      out_vy[idx] <- sum(w * vy) / w_sum
    }
  }

  # Keep grid nodes tightly hugging the cell manifold (CellOracle/RegVelo style)
  min_dens <- max(0.55, stats::quantile(dens[dens > 0.1], probs = 0.22, names = FALSE, na.rm = TRUE))
  mag <- sqrt(out_vx^2 + out_vy^2)
  keep <- (min_d_norm <= 1.05) & (dens >= min_dens) & (mag > 1e-12)
  if (sum(keep) < 4L) {
    keep <- (min_d_norm <= 1.6) & (dens > 0.05) & (mag > 1e-12)
  }
  res <- grid_df[keep, , drop = FALSE]
  if (nrow(res) == 0L) {
    return(data.frame(x = numeric(0), y = numeric(0), xend = numeric(0), yend = numeric(0), mag = numeric(0)))
  }
  mvx <- out_vx[keep]
  mvy <- out_vy[keep]
  mmag <- mag[keep]

  if (isTRUE(use_fixed_aspect)) {
    # Isotropic scaling when coord_fixed(ratio = 1) holds
    step_len <- sqrt(step_x^2 + step_y^2)
    ref_mag <- as.numeric(stats::quantile(mmag, probs = 0.90, names = FALSE, na.rm = TRUE))
    if (!is.finite(ref_mag) || ref_mag <= 1e-12) ref_mag <- max(mmag)
    target_len <- step_len * arrow_scale
    cap_len <- step_len * arrow_scale * 1.18

    scaled_x <- mvx / ref_mag * target_len
    scaled_y <- mvy / ref_mag * target_len
    scaled_len <- sqrt(scaled_x^2 + scaled_y^2)
    shrink <- ifelse(scaled_len > cap_len, cap_len / scaled_len, 1.0)
    scaled_x <- scaled_x * shrink
    scaled_y <- scaled_y * shrink
    rel_mag <- mmag / ref_mag
  } else {
    # Visual-normalized coordinate scaling for non-isotropic embeddings (aspect < 0.45 or > 2.2)
    # Preserves true screen-space vector angles while capping per-axis lengths to grid step_x / step_y
    uvx <- mvx / x_span
    uvy <- mvy / y_span
    umag <- sqrt(uvx^2 + uvy^2)
    ref_u <- as.numeric(stats::quantile(umag, probs = 0.90, names = FALSE, na.rm = TRUE))
    if (!is.finite(ref_u) || ref_u <= 1e-12) ref_u <- max(umag)
    u_step <- sqrt((step_x / x_span)^2 + (step_y / y_span)^2)
    u_target <- u_step * arrow_scale * 0.88
    u_cap <- u_step * arrow_scale * 1.08

    ux_s <- uvx / ref_u * u_target
    uy_s <- uvy / ref_u * u_target
    ulen <- sqrt(ux_s^2 + uy_s^2)
    shrink <- ifelse(ulen > u_cap, u_cap / ulen, 1.0)
    scaled_x <- ux_s * shrink * x_span
    scaled_y <- uy_s * shrink * y_span
    rel_mag <- umag / ref_u
  }

  # Strict boundary clamping: guarantee EVERY arrow endpoint stays inside safe plot area
  # and never clips canvas borders or penetrates bottom-left tidydr L-axis corridor
  safe_x_lo <- x_lim[1L] + 0.025 * x_span
  safe_x_hi <- x_lim[2L] - 0.025 * x_span
  safe_y_lo <- y_lim[1L] + 0.045 * y_span
  safe_y_hi <- y_lim[2L] - 0.025 * y_span
  l_axis_x_hi <- x_lim[1L] + 0.24 * x_span
  l_axis_y_hi <- y_lim[1L] + 0.24 * y_span

  for (i in seq_along(scaled_x)) {
    sx <- res$gx[i]
    sy <- res$gy[i]
    dx <- scaled_x[i]
    dy <- scaled_y[i]
    t_max <- 1.0
    if (dx < 0 && (sx + dx) < safe_x_lo) t_max <- min(t_max, max(0.0, (safe_x_lo - sx) / dx))
    if (dx > 0 && (sx + dx) > safe_x_hi) t_max <- min(t_max, max(0.0, (safe_x_hi - sx) / dx))
    if (dy < 0 && (sy + dy) < safe_y_lo) t_max <- min(t_max, max(0.0, (safe_y_lo - sy) / dy))
    if (dy > 0 && (sy + dy) > safe_y_hi) t_max <- min(t_max, max(0.0, (safe_y_hi - sy) / dy))
    # Prevent penetration into bottom-left tidydr L-axis corner box
    ex <- sx + dx * t_max
    ey <- sy + dy * t_max
    if (ex < l_axis_x_hi && ey < l_axis_y_hi && !(sx < l_axis_x_hi && sy < l_axis_y_hi)) {
      tx <- if (dx < 0 && sx >= l_axis_x_hi) max(0.0, (l_axis_x_hi - sx) / dx) else 1.0
      ty <- if (dy < 0 && sy >= l_axis_y_hi) max(0.0, (l_axis_y_hi - sy) / dy) else 1.0
      t_max <- min(t_max, max(tx, ty) * 0.95)
    }
    scaled_x[i] <- dx * t_max
    scaled_y[i] <- dy * t_max
  }

  # Filter tiny visual dust arrows (< 12% of ref magnitude) and near-zero clamped stubs
  final_u <- sqrt((scaled_x / x_span)^2 + (scaled_y / y_span)^2)
  vis <- (rel_mag >= 0.12) & (final_u >= 0.008)
  data.frame(
    x    = res$gx[vis],
    y    = res$gy[vis],
    xend = res$gx[vis] + scaled_x[vis],
    yend = res$gy[vis] + scaled_y[vis],
    mag  = mmag[vis]
  )
}

# Compute local developmental gradient vectors from pseudotime on cell positions (pure spatial gradient)
pseudotime_gradient_vectors <- function(x, y, pt, k_nn = 15L) {
  n <- length(x)
  k <- min(max(4L, k_nn), max(1L, n - 1L))
  gx <- numeric(n)
  gy <- numeric(n)
  x_sd <- max(stats::sd(x), 1e-6)
  y_sd <- max(stats::sd(y), 1e-6)
  xn <- x / x_sd
  yn <- y / y_sd
  for (i in seq_len(n)) {
    d2 <- (xn - xn[i])^2 + (yn - yn[i])^2
    ord <- order(d2)
    nbrs <- ord[2L:(k + 1L)]
    dpt <- pt[nbrs] - pt[i]
    dx <- x[nbrs] - x[i]
    dy <- y[nbrs] - y[i]
    dist <- sqrt(dx^2 + dy^2) + 1e-8
    w <- exp(-d2[nbrs] / (2 * max(stats::median(d2[nbrs]), 1e-4)))
    gx[i] <- sum(w * dpt * (dx / dist))
    gy[i] <- sum(w * dpt * (dy / dist))
  }
  list(vx = gx, vy = gy)
}

script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- if (length(script_arg) > 0L) {
  dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]), mustWork = FALSE)))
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

width_in     <- as.numeric(style$width_in)
height_in    <- as.numeric(style$height_in)
dpi_val      <- as.integer(style$dpi)
score_col    <- as.character(style$score_col)
grid_n       <- as.integer(style$grid_n)
arrow_scale  <- as.numeric(style$arrow_scale)
point_size   <- as.numeric(style$point_size)
bg_alpha     <- as.numeric(style$bg_alpha)
embed_label  <- as.character(style$embed_label)
font_family  <- as.character(style$font_family)
base_size    <- as.numeric(style$base_size)
show_lbls    <- isTRUE(style$show_cluster_labels)
legend_pos   <- as.character(style$legend_position)

if (!is.finite(width_in) || width_in < 6 || width_in > 26) stop("Invalid width_in.")
if (!is.finite(height_in) || height_in < 2.8 || height_in > 16) stop("Invalid height_in.")
if (is.na(dpi_val) || dpi_val < 72L || dpi_val > 1200L) stop("Invalid dpi.")
if (!score_col %in% c("inner_product", "fate_prob_delta")) stop("Invalid score_col (must be 'inner_product' or 'fate_prob_delta').")
if (is.na(grid_n) || grid_n < 4L || grid_n > 40L) stop("Invalid grid_n (must be in [4, 40]).")
if (!is.finite(arrow_scale) || arrow_scale <= 0 || arrow_scale > 5) stop("Invalid arrow_scale.")
if (!legend_pos %in% c("bottom", "top")) stop("Invalid legend_position (must be 'bottom' or 'top').")

csv_path <- file.path(cli$data, "perturbation-vector-field-table.csv")
if (!file.exists(csv_path)) stop(sprintf("Required input table not found: %s", basename(csv_path)))

df_raw <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE, progress = FALSE))
req_cols <- c("cell_id", "perturbation", "cell_type", "embed_1", "embed_2", "delta_1", "delta_2")
missing_cols <- setdiff(req_cols, colnames(df_raw))
if (length(missing_cols) > 0L) {
  stop(sprintf("Missing required column(s) in perturbation-vector-field-table.csv: %s", paste(missing_cols, collapse = ", ")))
}
if (nrow(df_raw) < 5L) stop("Input table must contain at least 5 cells.")

df <- df_raw %>%
  dplyr::mutate(
    cell_id         = trimws(as.character(cell_id)),
    perturbation    = trimws(as.character(perturbation)),
    cell_type       = trimws(as.character(cell_type)),
    embed_1         = suppressWarnings(as.numeric(embed_1)),
    embed_2         = suppressWarnings(as.numeric(embed_2)),
    delta_1         = suppressWarnings(as.numeric(delta_1)),
    delta_2         = suppressWarnings(as.numeric(delta_2)),
    pseudotime      = if ("pseudotime" %in% colnames(df_raw)) suppressWarnings(as.numeric(pseudotime)) else NA_real_,
    inner_product   = if ("inner_product" %in% colnames(df_raw)) suppressWarnings(as.numeric(inner_product)) else NA_real_,
    fate_prob_delta = if ("fate_prob_delta" %in% colnames(df_raw)) suppressWarnings(as.numeric(fate_prob_delta)) else NA_real_,
    method_id       = if ("method_id" %in% colnames(df_raw)) trimws(as.character(method_id)) else NA_character_
  )

if (any(!is.finite(df$embed_1)) || any(!is.finite(df$embed_2)) ||
    any(!is.finite(df$delta_1)) || any(!is.finite(df$delta_2))) {
  stop("Non-finite values detected in required numeric columns (embed_1, embed_2, delta_1, delta_2).")
}

# Separate optional WT/Control rows from primary KO perturbation rows (sorted for permutation invariance)
perts <- sort(unique(df$perturbation[nzchar(df$perturbation)]))
ctrl_perts <- perts[tolower(perts) %in% c("wt", "control", "ctrl", "wildtype")]
ko_perts <- setdiff(perts, ctrl_perts)
focus_pert <- if (length(ko_perts) > 0L) ko_perts[1L] else perts[1L]

df_ko <- df %>%
  dplyr::filter(perturbation == focus_pert) %>%
  dplyr::arrange(cell_id)
if (nrow(df_ko) < 5L) stop("Primary perturbation subset must contain at least 5 cells.")

df_wt <- if (length(ctrl_perts) > 0L) {
  df %>% dplyr::filter(perturbation == ctrl_perts[1L]) %>% dplyr::arrange(cell_id)
} else {
  NULL
}

# Deterministic cluster order & collision-safe truncation for long labels
ct_levels <- sort(unique(df_ko$cell_type))
ct_short_levels <- make.unique(truncate_label(ct_levels, 20L), sep = "#")
ct_map <- setNames(ct_short_levels, ct_levels)
df_ko$cell_type_short <- factor(unname(ct_map[df_ko$cell_type]), levels = ct_short_levels)
n_clusters <- length(ct_levels)
ct_cols <- setNames(recycle_pal(style$cluster_palette, n_clusters), levels(df_ko$cell_type_short))

# Adaptive grid density for small cell counts
eff_grid_n <- min(grid_n, max(6L, as.integer(round(sqrt(nrow(df_ko)) * 0.85))))

# Shared equal-box bounds across ALL 3 panels (Iron Law 8A), leaving clean corridor for tidydr L-axes
x_rng <- range(df_ko$embed_1, finite = TRUE)
y_rng <- range(df_ko$embed_2, finite = TRUE)
x_span <- max(diff(x_rng), 1e-4)
y_span <- max(diff(y_rng), 1e-4)
aspect_ratio <- y_span / x_span
use_fixed_aspect <- (aspect_ratio >= 0.45 && aspect_ratio <= 2.2)
x_lim <- x_rng + c(if (use_fixed_aspect) -0.09 else -0.14, 0.08) * x_span
y_lim <- y_rng + c(if (use_fixed_aspect) -0.10 else -0.22, 0.10) * y_span

# Developmental reference vectors for Panel A
dev_mode <- "none"
arrows_dev <- data.frame(x = numeric(0), y = numeric(0), xend = numeric(0), yend = numeric(0), mag = numeric(0))
if (!is.null(df_wt) && nrow(df_wt) >= 5L) {
  dev_mode <- "explicit_wt_vectors"
  arrows_dev <- smooth_vector_grid(df_wt$embed_1, df_wt$embed_2, df_wt$delta_1, df_wt$delta_2,
                                   x_lim, y_lim, grid_n = eff_grid_n, arrow_scale = arrow_scale,
                                   use_fixed_aspect = use_fixed_aspect)
} else if (sum(is.finite(df_ko$pseudotime)) >= 5L && diff(range(df_ko$pseudotime, na.rm = TRUE)) > 1e-9) {
  dev_mode <- "pseudotime_spatial_gradient"
  ok_pt <- is.finite(df_ko$pseudotime)
  gvec <- pseudotime_gradient_vectors(df_ko$embed_1[ok_pt], df_ko$embed_2[ok_pt], df_ko$pseudotime[ok_pt],
                                      k_nn = min(18L, max(5L, as.integer(nrow(df_ko) * 0.08))))
  arrows_dev <- smooth_vector_grid(df_ko$embed_1[ok_pt], df_ko$embed_2[ok_pt], gvec$vx, gvec$vy,
                                   x_lim, y_lim, grid_n = eff_grid_n, arrow_scale = arrow_scale,
                                   use_fixed_aspect = use_fixed_aspect)
}

# KO perturbation vectors for Panel B
arrows_ko <- smooth_vector_grid(df_ko$embed_1, df_ko$embed_2, df_ko$delta_1, df_ko$delta_2,
                                x_lim, y_lim, grid_n = eff_grid_n, arrow_scale = arrow_scale,
                                use_fixed_aspect = use_fixed_aspect)

# Score column for Panel C (strict zero-centered diverging scale)
active_score_col <- score_col
if (all(!is.finite(df_ko[[active_score_col]]))) {
  alt_col <- if (active_score_col == "inner_product") "fate_prob_delta" else "inner_product"
  if (any(is.finite(df_ko[[alt_col]]))) {
    active_score_col <- alt_col
  } else {
    # Fallback to delta projection onto pseudotime gradient if both optional score cols absent
    if (dev_mode == "pseudotime_spatial_gradient") {
      active_score_col <- "computed_dev_alignment"
      g_norm <- sqrt(gvec$vx^2 + gvec$vy^2) + 1e-9
      df_ko$computed_dev_alignment <- NA_real_
      df_ko$computed_dev_alignment[ok_pt] <- (df_ko$delta_1[ok_pt] * (gvec$vx / g_norm) +
                                              df_ko$delta_2[ok_pt] * (gvec$vy / g_norm))
    } else {
      active_score_col <- "vector_magnitude_signed"
      df_ko$vector_magnitude_signed <- df_ko$delta_1
    }
  }
}

df_ko$ps_val <- df_ko[[active_score_col]]
finite_ps <- df_ko$ps_val[is.finite(df_ko$ps_val)]
vmax <- if (length(finite_ps) > 0L) {
  as.numeric(stats::quantile(abs(finite_ps), probs = 0.98, names = FALSE, na.rm = TRUE))
} else {
  1.0
}
if (!is.finite(vmax) || vmax < 1e-9) vmax <- max(abs(finite_ps), 1.0, na.rm = TRUE)
df_ko$ps_clamped <- pmax(pmin(df_ko$ps_val, vmax), -vmax)

# Native tidydr::theme_dr() short corner L-axes shared across all 3 equal-box panels
dr_theme <- function() {
  tidydr::theme_dr(
    xlength = 0.22,
    ylength = 0.22,
    arrow = grid::arrow(length = grid::unit(1.8, "mm"), type = "closed")
  ) +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
      panel.grid        = ggplot2::element_blank(),
      axis.title        = ggplot2::element_text(colour = "#111111", size = base_size * 0.86, face = "bold", family = font_family),
      plot.title        = ggplot2::element_text(colour = "#111111", size = base_size * 1.06, face = "bold", hjust = 0.5, family = font_family, margin = ggplot2::margin(b = 4)),
      legend.background = ggplot2::element_rect(fill = "white", colour = NA),
      legend.key        = ggplot2::element_rect(fill = "white", colour = NA),
      legend.text       = ggplot2::element_text(colour = "#111111", size = base_size * 0.82, family = font_family),
      legend.title      = ggplot2::element_text(colour = "#111111", size = base_size * 0.84, face = "bold", family = font_family),
      legend.position   = legend_pos,
      legend.direction  = "horizontal",
      legend.justification = "center",
      legend.margin     = ggplot2::margin(t = 2, b = 2, l = 0, r = 0),
      plot.margin       = ggplot2::margin(t = 4, r = 6, b = 4, l = 6)
    )
}

coord_layer <- if (use_fixed_aspect) {
  ggplot2::coord_fixed(ratio = 1, xlim = x_lim, ylim = y_lim, clip = "on")
} else {
  ggplot2::coord_cartesian(xlim = x_lim, ylim = y_lim, clip = "on")
}

# Adaptive point size so dense vs sparse datasets both read richly
pt_sz <- if (nrow(df_ko) <= 100L) point_size * 1.55 else if (nrow(df_ko) <= 500L) point_size * 1.15 else point_size
arrow_lwd <- if (nrow(df_ko) <= 100L) 0.58 else 0.50
arrow_head <- grid::unit(1.65, "mm")

# Panel A: Reference Developmental Flow + Cell-type clusters
centroids <- df_ko %>%
  dplyr::group_by(cell_type_short) %>%
  dplyr::summarise(
    cx = stats::median(embed_1, na.rm = TRUE),
    cy = stats::median(embed_2, na.rm = TRUE),
    .groups = "drop"
  )

p_a <- ggplot2::ggplot(df_ko, ggplot2::aes(x = embed_1, y = embed_2)) +
  ggplot2::geom_point(
    ggplot2::aes(fill = cell_type_short),
    shape = 21, colour = "#222222", stroke = 0.22, size = pt_sz, alpha = 0.86
  )

if (nrow(arrows_dev) > 0L) {
  p_a <- p_a +
    ggplot2::geom_segment(
      data = arrows_dev,
      ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
      colour = "white", linewidth = arrow_lwd + 0.55, lineend = "round",
      arrow = grid::arrow(length = arrow_head, type = "closed"),
      inherit.aes = FALSE
    ) +
    ggplot2::geom_segment(
      data = arrows_dev,
      ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
      colour = as.character(style$arrow_color), linewidth = arrow_lwd, lineend = "round",
      arrow = grid::arrow(length = arrow_head, type = "closed"),
      inherit.aes = FALSE
    )
}

if (show_lbls && nrow(centroids) <= 16L) {
  set.seed(42L)
  p_a <- p_a +
    ggrepel::geom_label_repel(
      data = centroids,
      ggplot2::aes(x = cx, y = cy, label = as.character(cell_type_short)),
      fill = scales::alpha("white", 0.88),
      colour = "#111111",
      label.size = 0.28,
      label.padding = grid::unit(0.14, "lines"),
      fontface = "bold",
      size = base_size * 0.25,
      family = font_family,
      box.padding = 0.22,
      min.segment.length = 0.15,
      segment.colour = "#444444",
      segment.size = 0.30,
      max.overlaps = 30L,
      seed = 42L,
      inherit.aes = FALSE
    )
}

p_a <- p_a +
  ggplot2::scale_fill_manual(
    values = ct_cols, name = NULL,
    guide = ggplot2::guide_legend(
      nrow = if (n_clusters <= 5L) 1L else 2L,
      override.aes = list(size = 2.8, alpha = 0.95, stroke = 0.35)
    )
  ) +
  coord_layer +
  ggplot2::labs(
    title = as.character(style$panel_a_title),
    x = paste0(embed_label, " 1"),
    y = paste0(embed_label, " 2")
  ) +
  dr_theme()

# Panel B: Virtual KO Perturbation Vector Field
panel_b_title <- sprintf("%s (%s)", as.character(style$panel_b_title), focus_pert)
p_b <- ggplot2::ggplot(df_ko, ggplot2::aes(x = embed_1, y = embed_2)) +
  ggplot2::geom_point(
    ggplot2::aes(colour = cell_type_short),
    size = pt_sz * 0.95, alpha = bg_alpha, show.legend = FALSE
  ) +
  ggplot2::scale_colour_manual(values = ct_cols)

if (nrow(arrows_ko) > 0L) {
  p_b <- p_b +
    ggplot2::geom_segment(
      data = arrows_ko,
      ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
      colour = "white", linewidth = arrow_lwd + 0.60, lineend = "round",
      arrow = grid::arrow(length = arrow_head, type = "closed"),
      inherit.aes = FALSE
    ) +
    ggplot2::geom_segment(
      data = arrows_ko,
      ggplot2::aes(x = x, y = y, xend = xend, yend = yend),
      colour = as.character(style$arrow_color), linewidth = arrow_lwd + 0.05, lineend = "round",
      arrow = grid::arrow(length = arrow_head, type = "closed"),
      inherit.aes = FALSE
    )
}

p_b <- p_b +
  coord_layer +
  ggplot2::labs(
    title = panel_b_title,
    x = paste0(embed_label, " 1"),
    y = paste0(embed_label, " 2")
  ) +
  dr_theme()

# Panel C: Zero-Centered Perturbation Score (PS) Manifold (0.0 strictly neutral white)
# Order points by |ps_clamped| ascending so high-magnitude fate shifts are crisp on top
df_c <- df_ko %>% dplyr::arrange(abs(ps_clamped))
score_legend_title <- if (active_score_col == "fate_prob_delta") {
  "\u0394Fate Prob."
} else {
  "PS (Inner Prod.)"
}
ticks_c <- c(-vmax, 0, vmax)
tick_digits <- if (vmax < 0.05) 3L else if (vmax < 0.5) 2L else 1L
tick_labs_c <- fmt_minus(formatC(ticks_c, format = "f", digits = tick_digits))

p_c <- ggplot2::ggplot(df_c, ggplot2::aes(x = embed_1, y = embed_2)) +
  ggplot2::geom_point(
    ggplot2::aes(fill = ps_clamped),
    shape = 21, colour = "#333333", stroke = 0.24, size = pt_sz, alpha = 0.94
  ) +
  ggplot2::scale_fill_gradient2(
    low = as.character(style$div_low_color),
    mid = as.character(style$div_mid_color),
    high = as.character(style$div_high_color),
    midpoint = 0.0,
    limits = c(-vmax, vmax),
    breaks = ticks_c,
    labels = tick_labs_c,
    name = score_legend_title,
    guide = ggplot2::guide_colorbar(
      direction = "horizontal",
      title.position = "left",
      title.vjust = 0.80,
      barwidth = grid::unit(3.0, "cm"),
      barheight = grid::unit(0.24, "cm"),
      frame.colour = "#111111",
      frame.linewidth = 0.50,
      ticks.colour = "#111111",
      ticks.linewidth = 0.45
    )
  ) +
  coord_layer +
  ggplot2::labs(
    title = as.character(style$panel_c_title),
    x = paste0(embed_label, " 1"),
    y = paste0(embed_label, " 2")
  ) +
  dr_theme()

combined <- (p_a | p_b | p_c) +
  patchwork::plot_layout(widths = c(1, 1, 1)) +
  patchwork::plot_annotation(
    title = if (nzchar(as.character(style$title))) as.character(style$title) else NULL,
    tag_levels = "A",
    theme = ggplot2::theme(
      plot.title = ggplot2::element_text(
        face = "bold", size = base_size * 1.18, colour = "#111111",
        hjust = 0, family = font_family, margin = ggplot2::margin(b = 4)
      ),
      plot.tag = ggplot2::element_text(
        face = "bold", size = base_size * 1.25, colour = "#111111", family = font_family
      ),
      plot.margin = ggplot2::margin(t = 6, r = 6, b = 6, l = 6)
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

all_arrows <- dplyr::bind_rows(arrows_dev, arrows_ko)
arrows_within_bounds <- if (nrow(all_arrows) > 0L) {
  all(all_arrows$xend >= x_lim[1L] & all_arrows$xend <= x_lim[2L] &
      all_arrows$yend >= y_lim[1L] & all_arrows$yend <= y_lim[2L])
} else {
  TRUE
}

params_used <- list(
  template_id = "perturbation-fate-vector-triptych",
  interface = "perturbation-vector-field-table",
  input_file = basename(csv_path),
  focus_perturbation = focus_pert,
  method_id = if (!all(is.na(df_ko$method_id))) df_ko$method_id[1L] else NULL,
  n_cells = nrow(df_ko),
  n_clusters = n_clusters,
  clusters = ct_levels,
  developmental_flow_mode = dev_mode,
  n_dev_arrows = nrow(arrows_dev),
  n_ko_arrows = nrow(arrows_ko),
  arrows_within_bounds = arrows_within_bounds,
  aspect_ratio = round(aspect_ratio, 5),
  use_fixed_aspect = use_fixed_aspect,
  effective_grid_n = eff_grid_n,
  active_score_column = active_score_col,
  score_symmetric_limit = round(vmax, 6),
  score_midpoint = 0.0,
  equal_box_xlim = round(x_lim, 5),
  equal_box_ylim = round(y_lim, 5),
  style_effective = style
)
jsonlite::write_json(
  params_used,
  path = file.path(cli$out, "params_used.json"),
  auto_unbox = TRUE,
  pretty = TRUE,
  null = "null"
)
