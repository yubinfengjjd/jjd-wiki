#!/usr/bin/env Rscript
# ==============================================================================
# Project-Level Geometric Primitives for 2026-wang-arthritis-cnbp (Plan A)
# Enforces 12th-dimension primitive_geometry_scale across Fig 6/7/8 & Wave 4:
#   - Unified correlation scatter point diameter (calibrated to 400-DPI Fig 6C)
#   - Explicit physical mm cell-size ComplexHeatmap wrapper (no stretched noodles)
#   - Native Visium spatial card (~1.18:1) & narrow vertical bar/box (~0.85:1)
#     helper with orient_fn hook for Batch 2 runs/visium_orientation_check.json.
# Zero hardcoded local paths.
# ==============================================================================

.jtm_prim_dir <- local({
  fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(fa) > 0L) {
    d <- dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/"))
    if (file.exists(file.path(d, "theme_tokens.R"))) return(d)
    p2 <- file.path(dirname(dirname(d)), "figures")
    if (file.exists(file.path(p2, "theme_tokens.R"))) return(p2)
  }
  pr <- Sys.getenv("PAPER_ROOT", unset = "")
  if (nzchar(pr) && file.exists(file.path(pr, "src", "figures", "theme_tokens.R"))) {
    return(file.path(pr, "src", "figures"))
  }
  getwd()
})

if (!exists("JTM_FONT", inherits = TRUE)) {
  source(file.path(.jtm_prim_dir, "theme_tokens.R"))
}

# ---- Unified Correlation Scatter Geometry Tokens (13.6-14.0 in double-width canvas) ----
# Calibrated to 400-DPI Fig 6C (~7.0 pt outer dot diameter on 13.6 in canvas).
JTM_CORR_PT_SIZE   <- 3.20
JTM_CORR_PT_STROKE <- 0.50
JTM_CORR_PT_ALPHA  <- 0.86
JTM_CORR_LM_LWD    <- 0.80
JTM_CORR_FILL      <- "#7BBCE0"
JTM_CORR_BORDER    <- "#2D688E"
JTM_CORR_LM_COL    <- "#556E82"
JTM_CORR_CI_FILL   <- "#CBD6DF"

# ---- 1. Unified Correlation Scatter Plotter (Fig 6C, Fig 7L/7N, Wave 4) ----
plot_jtm_corr_scatter <- function(
    df,
    x_col,
    y_col,
    rho,
    p_value,
    fdr_bh      = NULL,
    x_lab       = x_col,
    y_lab       = NULL,
    show_y      = TRUE,
    y_lim       = NULL,
    fill_col    = JTM_CORR_FILL,
    border_col  = JTM_CORR_BORDER,
    lm_col      = JTM_CORR_LM_COL,
    ci_fill     = JTM_CORR_CI_FILL,
    pt_size     = JTM_CORR_PT_SIZE,
    pt_stroke   = JTM_CORR_PT_STROKE,
    pt_alpha    = JTM_CORR_PT_ALPHA,
    lm_lwd      = JTM_CORR_LM_LWD,
    base_size   = 8.4,
    stat_size   = 2.30,
    x_breaks_n  = 4L,
    y_breaks_n  = 4L
) {
  d <- df[is.finite(df[[x_col]]) & is.finite(df[[y_col]]), , drop = FALSE]
  xr <- range(d[[x_col]], na.rm = TRUE)
  yr <- if (!is.null(y_lim)) y_lim else range(d[[y_col]], na.rm = TRUE)
  yspan <- max(diff(yr), 0.05)

  l1 <- sprintf(
    'bolditalic("R")*bold(" = %s, ")*bolditalic("P")*bold(" %s")',
    fmt_minus(sprintf("%.2f", as.numeric(rho))),
    fmt_p_str(as.numeric(p_value))
  )

  p <- ggplot(d, aes(x = .data[[x_col]], y = .data[[y_col]])) +
    geom_smooth(
      method = "lm", formula = y ~ x, se = TRUE,
      colour = lm_col, fill = ci_fill, linewidth = lm_lwd, alpha = 0.55
    ) +
    geom_point(
      shape = 21, fill = fill_col, colour = border_col,
      stroke = pt_stroke, size = pt_size, alpha = pt_alpha
    ) +
    annotate(
      "text", x = xr[1], y = yr[2] + 0.16 * yspan,
      label = l1, parse = TRUE, hjust = 0,
      family = JTM_FONT, size = stat_size, colour = "#111111"
    )

  if (!is.null(fdr_bh) && is.finite(as.numeric(fdr_bh))) {
    l2 <- sprintf('bolditalic("FDR")*bold(" = %.3f")', as.numeric(fdr_bh))
    p <- p + annotate(
      "text", x = xr[1], y = yr[2] + 0.05 * yspan,
      label = l2, parse = TRUE, hjust = 0,
      family = JTM_FONT, size = stat_size, colour = "#111111"
    )
  }

  p +
    scale_x_continuous(breaks = pretty_breaks(n = x_breaks_n)) +
    scale_y_continuous(breaks = pretty_breaks(n = y_breaks_n)) +
    coord_cartesian(ylim = c(yr[1] - 0.06 * yspan, yr[2] + 0.27 * yspan)) +
    labs(x = x_lab, y = if (show_y) y_lab else NULL) +
    theme_jtm_open(base_size = base_size) +
    theme(
      axis.text.y  = if (show_y) element_text(size = base_size - 0.8, face = "bold") else element_blank(),
      axis.ticks.y = if (show_y) element_line(colour = "#111111", linewidth = 0.40) else element_blank(),
      axis.title.x = element_text(size = base_size, face = "bold"),
      axis.title.y = if (show_y) element_text(size = base_size, face = "bold") else element_blank(),
      plot.margin  = margin(2, 4, 4, if (show_y) 6 else 2)
    )
}

# ---- 2. Explicit Physical-Cell Gene Heatmap Wrapper (Fig 7J, Wave 4) ----
plot_jtm_gene_heatmap <- function(
    mat,
    col_fun,
    cell_w_mm      = 3.8,
    cell_h_mm      = 3.8,
    legend_title   = "Expression",
    legend_pos     = c("bottom_left", "bottom", "right"),
    legend_at      = NULL,
    legend_labels  = NULL,
    legend_x_mm    = 3.5,
    legend_y_mm    = 2.5,
    row_side       = "right",
    col_rot        = 45,
    border_col     = "#222222",
    rect_col       = "white",
    rect_lwd       = 0.5,
    cluster_rows   = FALSE,
    cluster_cols   = FALSE,
    row_font_pt    = 7.8,
    col_font_pt    = 7.8,
    top_annotation = NULL,
    left_annotation = NULL,
    ...
) {
  suppressPackageStartupMessages({
    library(ComplexHeatmap)
    library(grid)
  })
  legend_pos <- match.arg(legend_pos)
  is_horiz <- legend_pos %in% c("bottom_left", "bottom")

  lgd_params <- list(
    direction      = if (is_horiz) "horizontal" else "vertical",
    title_position = if (is_horiz) "topcenter" else "topleft",
    title_gp       = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.6),
    labels_gp      = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.0),
    legend_width   = if (is_horiz) grid::unit(22, "mm") else NULL,
    grid_height    = grid::unit(2.6, "mm"),
    border         = "#222222"
  )
  if (!is.null(legend_at))     lgd_params$at     <- legend_at
  if (!is.null(legend_labels)) lgd_params$labels <- legend_labels

  ht <- ComplexHeatmap::Heatmap(
    mat,
    name               = legend_title,
    col                = col_fun,
    width              = ncol(mat) * grid::unit(cell_w_mm, "mm"),
    height             = nrow(mat) * grid::unit(cell_h_mm, "mm"),
    cluster_rows       = cluster_rows,
    cluster_columns    = cluster_cols,
    row_names_side     = row_side,
    row_names_gp       = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = row_font_pt, col = "#111111"),
    column_names_rot   = col_rot,
    column_names_gp    = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = col_font_pt, col = "#111111"),
    border             = border_col,
    rect_gp            = grid::gpar(col = rect_col, lwd = rect_lwd),
    top_annotation     = top_annotation,
    left_annotation    = left_annotation,
    heatmap_legend_param = lgd_params,
    ...
  )

  list(
    ht = ht,
    draw = function(padding = grid::unit(c(3, 3, 3, 3), "mm")) {
      if (legend_pos == "bottom_left") {
        ComplexHeatmap::draw(
          ht,
          show_heatmap_legend = FALSE,
          padding             = padding
        )
        lgd_args <- list(
          col_fun        = col_fun,
          title          = legend_title,
          direction      = "horizontal",
          title_position = "topcenter",
          title_gp       = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.6),
          labels_gp      = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.0),
          legend_width   = grid::unit(22, "mm"),
          grid_height    = grid::unit(2.6, "mm"),
          border         = "#222222"
        )
        if (!is.null(legend_at))     lgd_args$at     <- legend_at
        if (!is.null(legend_labels)) lgd_args$labels <- legend_labels
        lgd <- do.call(ComplexHeatmap::Legend, lgd_args)
        ComplexHeatmap::draw(lgd, x = grid::unit(legend_x_mm, "mm"), y = grid::unit(legend_y_mm, "mm"), just = c("left", "bottom"))
      } else {
        ComplexHeatmap::draw(
          ht,
          heatmap_legend_side  = legend_pos,
          align_heatmap_legend = "heatmap_center",
          padding              = padding
        )
      }
    }
  )
}

# Verified horizontal Visium transform (runs/visium_orientation_check.json):
# corr(spatial_x, array_row) = +1.0, corr(spatial_y, array_col) = -1.0
# -> x_plot = -spatial_y (+array_col), y_plot = -spatial_x (-array_row)
jtm_visium_orient_horiz <- function(d) {
  d$x_plot <- -as.numeric(d$spatial_y)
  d$y_plot <- -as.numeric(d$spatial_x)
  d
}

# ---- 3. Native Visium Spatial Card (~1.18:1) & Narrow Bar/Box Helper (~0.85:1) ----
# Reserves orient_fn(df) for Batch 2 wiring to runs/visium_orientation_check.json.
plot_jtm_visium_card <- function(
    spots_df,
    x_col       = "imagerow",
    y_col       = "imagecol",
    fill_col    = NULL,
    title       = "",
    header_fill = "#188B44",
    card_aspect = 1.18,
    bar_aspect  = 0.85,
    pt_size     = 1.15,
    palette     = NULL,
    orient_fn   = NULL,
    base_size   = 8.2
) {
  d <- as.data.frame(spots_df)
  if (is.function(orient_fn)) {
    d <- orient_fn(d)
  }
  xr <- range(d[[x_col]], na.rm = TRUE)
  yr <- range(d[[y_col]], na.rm = TRUE)
  xc <- mean(xr); yc <- mean(yr)
  span_x <- max(diff(xr), 1e-6)
  span_y <- max(diff(yr), 1e-6)
  # Enforce exact card_aspect (width / height) without distorting spot geometry (coord_fixed ratio=1)
  half_h <- max(span_y * 0.54, (span_x * 0.54) / card_aspect)
  half_w <- half_h * card_aspect

  p <- ggplot(d, aes(x = .data[[x_col]], y = .data[[y_col]], colour = .data[[fill_col]])) +
    geom_point(size = pt_size, alpha = 0.92) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h), expand = FALSE) +
    labs(title = title, x = NULL, y = NULL) +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.title      = element_text(family = JTM_FONT, face = "bold", size = base_size + 0.6, hjust = 0.5,
                                     colour = "#111111", margin = margin(b = 2)),
      panel.border    = element_rect(fill = NA, colour = "#222222", linewidth = 0.45),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin     = margin(4, 4, 4, 4)
    )

  if (!is.null(palette)) {
    if (is.numeric(d[[fill_col]])) {
      p <- p + scale_colour_gradientn(colours = palette, name = NULL)
    } else {
      p <- p + scale_colour_manual(values = palette, name = NULL)
    }
  }
  attr(p, "jtm_card_aspect") <- card_aspect
  attr(p, "jtm_bar_aspect")  <- bar_aspect
  p
}
