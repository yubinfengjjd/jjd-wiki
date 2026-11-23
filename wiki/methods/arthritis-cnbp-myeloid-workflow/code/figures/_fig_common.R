# Paper #4 (pmc13169754) Common Plotting Theme, Palette Loader, Layout Helpers & Data Integrity Assertions
suppressPackageStartupMessages({
  library(jsonlite)
  library(ggplot2)
  library(grid)
})

load_paper4_palette <- function(palette_path = "E:/research-wiki-env/sources/papers/pmc13169754/src/figures/palette.json") {
  if (!file.exists(palette_path)) {
    stop(sprintf("Palette file not found: %s", palette_path))
  }
  jsonlite::fromJSON(palette_path, simplifyVector = TRUE)
}

# Read exact width, height, and aspect ratio directly from PNG IHDR header
get_png_dims <- function(path) {
  con <- file(path, "rb")
  on.exit(close(con), add = TRUE)
  raw_hdr <- readBin(con, "raw", n = 24)
  if (length(raw_hdr) < 24) stop(sprintf("Invalid PNG header: %s", path))
  w <- sum(as.integer(raw_hdr[17:20]) * c(16777216, 65536, 256, 1))
  h <- sum(as.integer(raw_hdr[21:24]) * c(16777216, 65536, 256, 1))
  list(width = w, height = h, aspect = w / h)
}

assert_heatmap_nonzero_variance <- function(mat, label = "heatmap", min_var = 1e-10) {
  m <- as.matrix(mat)
  if (nrow(m) == 0 || ncol(m) == 0) {
    stop(sprintf("[%s] Empty matrix (%dx%d)", label, nrow(m), ncol(m)))
  }
  if (any(!is.finite(m))) {
    stop(sprintf("[%s] Non-finite values (NA/NaN/Inf) detected in matrix", label))
  }
  row_vars <- apply(m, 1, stats::var, na.rm = TRUE)
  bad <- which(is.na(row_vars) | row_vars <= min_var)
  if (length(bad) > 0) {
    rnames <- rownames(m)[bad]
    stop(sprintf("[%s] Zero/constant variance rows detected (%d rows): %s",
                 label, length(bad), paste(head(rnames, 10), collapse = ", ")))
  }
  invisible(TRUE)
}

assert_no_flat_violin <- function(df, group_col, value_col, label = "violin", min_nonzero_groups = 1L) {
  if (!all(c(group_col, value_col) %in% colnames(df))) {
    stop(sprintf("[%s] Missing required columns (%s, %s)", label, group_col, value_col))
  }
  vals <- as.numeric(df[[value_col]])
  if (all(!is.finite(vals)) || stats::var(vals, na.rm = TRUE) <= 1e-12) {
    stop(sprintf("[%s] Value column '%s' is entirely constant/zero", label, value_col))
  }
  grp_vars <- tapply(vals, df[[group_col]], function(x) stats::var(x, na.rm = TRUE))
  nonzero_grps <- sum(!is.na(grp_vars) & grp_vars > 1e-12)
  if (nonzero_grps < min_nonzero_groups) {
    stop(sprintf("[%s] Fewer than %d groups have non-zero variance in '%s'",
                 label, min_nonzero_groups, value_col))
  }
  invisible(TRUE)
}

assert_series_distinct <- function(series_list, label = "multi_series", tol = 1e-10) {
  n <- length(series_list)
  if (n < 2) return(invisible(TRUE))
  nms <- names(series_list)
  if (is.null(nms)) nms <- paste0("series_", seq_len(n))
  for (i in seq_len(n - 1)) {
    for (j in (i + 1):n) {
      a <- as.numeric(series_list[[i]])
      b <- as.numeric(series_list[[j]])
      if (length(a) == length(b) && length(a) > 0) {
        if (all(abs(a - b) <= tol, na.rm = TRUE)) {
          stop(sprintf("[%s] Duplicate/identical series detected: '%s' == '%s'", label, nms[i], nms[j]))
        }
      }
    }
  }
  invisible(TRUE)
}

fmt_p_pub <- function(p) {
  vapply(as.numeric(p), function(x) {
    if (!is.finite(x)) return("P = NA")
    if (x < 2.2e-16) return("P < 2.2e-16")
    if (x < 0.001) return(sprintf("P = %.2e", x))
    sprintf("P = %.3f", x)
  }, character(1))
}

theme_paper4_pub <- function(base_size = 8.5, base_family = "serif") {
  theme_classic(base_size = base_size, base_family = base_family) +
    theme(
      text = element_text(color = "black", family = base_family),
      axis.line = element_line(color = "black", linewidth = 0.65),
      axis.ticks = element_line(color = "black", linewidth = 0.55),
      axis.ticks.length = unit(0.11, "cm"),
      axis.text = element_text(color = "black", family = base_family, size = base_size - 0.8),
      axis.title = element_text(color = "black", family = base_family, size = base_size + 0.2, face = "bold"),
      plot.title = element_text(color = "black", family = base_family, size = base_size + 0.6, hjust = 0.5, face = "bold"),
      legend.background = element_blank(),
      legend.key = element_blank(),
      legend.text = element_text(color = "black", family = base_family, size = base_size - 0.8),
      legend.title = element_text(color = "black", family = base_family, size = base_size - 0.3, face = "bold"),
      strip.background = element_rect(fill = "#F3F5F8", color = NA),
      strip.text = element_text(color = "black", family = base_family, face = "bold", size = base_size - 0.3),
      plot.background = element_rect(fill = "white", color = NA),
      panel.background = element_rect(fill = "white", color = NA)
    )
}

# Compute tight UMAP framing using [1%, 99%] quantiles + 6% padding
tight_umap_limits <- function(x_vals, y_vals, q_low = 0.01, q_high = 0.99, pad = 0.06) {
  qx <- as.numeric(stats::quantile(x_vals, probs = c(q_low, q_high), na.rm = TRUE))
  qy <- as.numeric(stats::quantile(y_vals, probs = c(q_low, q_high), na.rm = TRUE))
  dx <- max(diff(qx), 1e-6)
  dy <- max(diff(qy), 1e-6)
  list(
    xlim = c(qx[1] - pad * dx, qx[2] + pad * dx),
    ylim = c(qy[1] - pad * dy, qy[2] + pad * dy)
  )
}

# Add bottom-left L-shaped UMAP1 / UMAP2 arrows to a ggplot object with tight quantile framing
add_umap_l_axes <- function(p, x_vals, y_vals, frac = 0.24, x_lab = "UMAP1", y_lab = "UMAP2",
                            text_size = 2.8, tight = TRUE, q_low = 0.01, q_high = 0.99, pad = 0.06,
                            family = "serif") {
  if (tight) {
    lims <- tight_umap_limits(x_vals, y_vals, q_low = q_low, q_high = q_high, pad = pad)
    xr <- lims$xlim
    yr <- lims$ylim
  } else {
    xr <- range(x_vals, na.rm = TRUE)
    yr <- range(y_vals, na.rm = TRUE)
  }
  dx <- max(diff(xr), 1e-6); dy <- max(diff(yr), 1e-6)
  x0 <- xr[1] - 0.02 * dx
  y0 <- yr[1] - 0.02 * dy
  x1 <- x0 + frac * dx
  y1 <- y0 + frac * dy
  arr <- arrow(length = unit(0.16, "cm"), type = "closed")
  p +
    annotate("segment", x = x0, y = y0, xend = x1, yend = y0, linewidth = 0.65, color = "black", arrow = arr) +
    annotate("segment", x = x0, y = y0, xend = x0, yend = y1, linewidth = 0.65, color = "black", arrow = arr) +
    annotate("text", x = (x0 + x1) / 2, y = y0 - 0.055 * dy, label = x_lab, size = text_size,
             fontface = "bold", family = family, color = "black") +
    annotate("text", x = x0 - 0.055 * dx, y = (y0 + y1) / 2, label = y_lab, size = text_size,
             fontface = "bold", family = family, color = "black", angle = 90) +
    coord_fixed(ratio = dx / dy, xlim = c(x0 - 0.10 * dx, xr[2] + 0.02 * dx),
                ylim = c(y0 - 0.10 * dy, yr[2] + 0.02 * dy), clip = "off") +
    theme_void(base_family = family) +
    theme(
      text = element_text(color = "black", family = family),
      plot.title = element_text(color = "black", family = family, face = "bold", hjust = 0.5),
      legend.text = element_text(color = "black", family = family),
      legend.title = element_text(color = "black", family = family, face = "bold"),
      plot.background = element_rect(fill = "white", color = NA)
    )
}

# Smooth per-cluster 2D KDE iso-contours (replaces angular chull triangles)
build_cluster_kde_contours <- function(df, group_col, xlims, ylims, n_grid = 120L,
                                       level_frac = 0.22, min_cells = 8L, bw_floor_frac = 0.10) {
  dx <- max(diff(xlims), 1e-6)
  dy <- max(diff(ylims), 1e-6)
  groups <- unique(as.character(df[[group_col]]))
  out_list <- list()
  cid <- 0L
  for (g in groups) {
    sub <- df[as.character(df[[group_col]]) == g, , drop = FALSE]
    if (nrow(sub) < min_cells) next
    xv <- sub$UMAP_1; yv <- sub$UMAP_2
    # Guard degenerate variance / bandwidth
    hx <- suppressWarnings(MASS::bandwidth.nrd(xv))
    hy <- suppressWarnings(MASS::bandwidth.nrd(yv))
    if (!is.finite(hx) || hx <= 1e-6) hx <- dx * bw_floor_frac
    if (!is.finite(hy) || hy <= 1e-6) hy <- dy * bw_floor_frac
    hx <- max(hx, dx * bw_floor_frac)
    hy <- max(hy, dy * bw_floor_frac)
    kd <- tryCatch(
      MASS::kde2d(xv, yv, h = c(hx, hy), n = n_grid, lims = c(xlims, ylims)),
      error = function(e) NULL
    )
    if (is.null(kd) || max(kd$z, na.rm = TRUE) <= 0) next
    lvl <- max(kd$z, na.rm = TRUE) * level_frac
    clines <- grDevices::contourLines(kd$x, kd$y, kd$z, levels = lvl)
    if (length(clines) == 0) next
    for (cl in clines) {
      if (length(cl$x) < 6) next
      cid <- cid + 1L
      out_list[[cid]] <- data.frame(
        UMAP_1 = cl$x,
        UMAP_2 = cl$y,
        contour_id = paste0(g, "__", cid),
        cluster = g,
        stringsAsFactors = FALSE
      )
    }
  }
  if (length(out_list) == 0) {
    return(data.frame(UMAP_1 = numeric(0), UMAP_2 = numeric(0), contour_id = character(0), cluster = character(0)))
  }
  res <- do.call(rbind, out_list)
  names(res)[4] <- group_col
  res
}

# High-resolution 2D KDE raster helper (n = 200 grid)
make_kde_raster_df <- function(x_vals, y_vals, xlims, ylims, n_grid = 200L) {
  dx <- max(diff(xlims), 1e-6)
  dy <- max(diff(ylims), 1e-6)
  hx <- suppressWarnings(MASS::bandwidth.nrd(x_vals))
  hy <- suppressWarnings(MASS::bandwidth.nrd(y_vals))
  if (!is.finite(hx) || hx <= 1e-6) hx <- dx * 0.12
  if (!is.finite(hy) || hy <= 1e-6) hy <- dy * 0.12
  kd <- MASS::kde2d(x_vals, y_vals, h = c(max(hx, dx * 0.08), max(hy, dy * 0.08)), n = n_grid, lims = c(xlims, ylims))
  kd_df <- expand.grid(x = kd$x, y = kd$y)
  kd_df$z <- as.vector(kd$z) / max(kd$z, 1e-12)
  kd_df
}

# Full-width pastel section banner (PB pink, Synovium blue, RA navy, PsA green)
make_section_banner <- function(label, fill_hex, text_col = "black", font_size = 3.6, family = "serif") {
  ggplot() +
    annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = fill_hex, color = NA) +
    annotate("text", x = 0.5, y = 0.5, label = label, color = text_col, fontface = "bold", family = family, size = font_size) +
    scale_x_continuous(expand = c(0, 0), limits = c(0, 1)) +
    scale_y_continuous(expand = c(0, 0), limits = c(0, 1)) +
    theme_void(base_family = family) +
    theme(plot.margin = margin(1, 2, 1, 2))
}

# Clean styled honest exclusion slot (never fabricates cartoons, microscopy, or login-gated cohorts)
make_exclusion_slot <- function(header_label, badge_text, body_lines,
                                header_fill = "#DCE6F2", header_col = "#1B2A4A",
                                border_col = "#7D95B5", bg_fill = "#FAFBFD", family = "serif") {
  body_txt <- paste(body_lines, collapse = "\n")
  ggplot() +
    annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = bg_fill, color = border_col, linewidth = 0.75) +
    annotate("rect", xmin = 0, xmax = 1, ymin = 0.86, ymax = 1, fill = header_fill, color = border_col, linewidth = 0.75) +
    annotate("text", x = 0.5, y = 0.93, label = header_label, color = header_col, fontface = "bold", family = family, size = 3.3) +
    annotate("label", x = 0.5, y = 0.68, label = badge_text, fill = "#EEF2F7", color = "#334E68",
             label.size = 0.35, fontface = "bold", family = family, size = 2.8) +
    annotate("text", x = 0.5, y = 0.34, label = body_txt, color = "#3A4A5C", family = family, size = 2.55, lineheight = 1.25) +
    scale_x_continuous(expand = c(0, 0), limits = c(0, 1)) +
    scale_y_continuous(expand = c(0, 0), limits = c(0, 1)) +
    theme_void(base_family = family) +
    theme(plot.margin = margin(3, 3, 3, 3))
}

# Save both PNG (300 dpi) and PDF cleanly
save_fig_dual <- function(plot_obj, out_prefix, width_in, height_in, dpi = 300) {
  dir.create(dirname(out_prefix), recursive = TRUE, showWarnings = FALSE)
  png_path <- paste0(out_prefix, ".png")
  pdf_path <- paste0(out_prefix, ".pdf")
  ggsave(png_path, plot = plot_obj, width = width_in, height = height_in, dpi = dpi, bg = "white", limitsize = FALSE)
  ggsave(pdf_path, plot = plot_obj, width = width_in, height = height_in, bg = "white", limitsize = FALSE)
  cat(sprintf("Saved %s (.png & .pdf): %.2f x %.2f in @ %d dpi\n", out_prefix, width_in, height_in, dpi))
}
