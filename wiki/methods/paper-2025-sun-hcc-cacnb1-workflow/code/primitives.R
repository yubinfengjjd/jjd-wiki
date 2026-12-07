# ==============================================================================
# src/primitives.R
# Reusable Plan-A Plotting Primitives for Sun et al., IJBM 2025 (2025-sun-hcc-cacnb1)
# STRICT DECOUPLING: ZERO statistical hypothesis testing or model refitting.
# All statistics, p-values, correlations, AUCs, and CIs are read from T2 frozen tables/RDS.
# ==============================================================================

if (!exists("PAPER_ROOT")) {
  stop("Please source src/theme_tokens.R before src/primitives.R")
}

# ------------------------------------------------------------------------------
# Primitive 1: Density Scatter + Linear Trend + Slim Inside Colorbar (Fig 2K, 6B/C, 10C/D)
# ------------------------------------------------------------------------------
prim_density_scatter <- function(
  df, x_col, y_col,
  r_val, p_val, n_val,
  x_lab = "MBDS", y_lab = "ECM assembly",
  pt_size = CORR_PT_SIZE,
  pt_alpha = CORR_PT_ALPHA,
  lm_lwd = LWD_CORR_LM,
  lm_col = "#C4C4C4",
  show_n = TRUE
) {
  suppressPackageStartupMessages({
    library(ggpointdensity)
    library(viridis)
  })
  d <- data.frame(
    x = as.numeric(df[[x_col]]),
    y = as.numeric(df[[y_col]])
  )
  d <- d[is.finite(d$x) & is.finite(d$y), , drop = FALSE]

  # Deterministic OLS line via pure closed-form covariance (no cor.test / lm inference)
  mx <- mean(d$x); my <- mean(d$y)
  slope <- sum((d$x - mx) * (d$y - my)) / sum((d$x - mx)^2)
  intercept <- my - slope * mx
  x_rng <- range(d$x)
  line_df <- data.frame(
    x = x_rng,
    y = intercept + slope * x_rng
  )

  p_txt <- fmt_p_display(p_val)
  stat_label <- if (show_n) {
    sprintf("r = %.3f\n%s\nn = %d", r_val, p_txt, as.integer(n_val))
  } else {
    sprintf("r = %.3f\n%s", r_val, p_txt)
  }
  stat_label <- fmt_minus(stat_label)

  ggplot(d, aes(x = x, y = y)) +
    ggpointdensity::geom_pointdensity(size = pt_size, alpha = pt_alpha, shape = 16) +
    geom_line(data = line_df, aes(x = x, y = y), colour = lm_col, linewidth = lm_lwd, inherit.aes = FALSE) +
    viridis::scale_color_viridis(
      option = "D",
      name = "neighbors",
      breaks = c(50, 100),
      guide = guide_colorbar(
        barwidth  = unit(7, "pt"),
        barheight = unit(26, "pt"),
        title.position = "top",
        title.hjust = 0,
        ticks = FALSE,
        frame.colour = NA
      )
    ) +
    annotate(
      "text",
      x = Inf, y = -Inf,
      label = stat_label,
      hjust = 1.08, vjust = -0.22,
      size = PT_ANNOT / ggplot2::.pt,
      colour = INK_BLACK,
      lineheight = 1.05
    ) +
    scale_x_continuous(labels = fmt_num_axis()) +
    scale_y_continuous(labels = fmt_num_axis()) +
    labs(x = x_lab, y = y_lab) +
    theme_sun_classic() +
    theme(
      legend.position = c(0.24, 0.81),
      legend.background = element_rect(fill = alpha("white", 0.78), colour = NA),
      legend.title = element_text(size = 8.2, colour = INK_BLACK),
      legend.text  = element_text(size = 7.6, colour = INK_BLACK),
      legend.margin = margin(1, 2, 1, 2),
      plot.margin = margin(6, 6, 4, 4)
    )
}

# ------------------------------------------------------------------------------
# Primitive 2A: Single-Cohort Borderless Translucent Violin + Boxplot (Fig 2B-J)
# ------------------------------------------------------------------------------
prim_violin_box_cohort <- function(
  df, group_col, val_col, group_levels,
  box_pal, violin_pal,
  star_label,
  cohort_label = NULL,
  top_title = NULL,
  y_lab = "MBDS (z-score)",
  notched = TRUE,
  show_y_title = TRUE,
  closed_box = FALSE
) {
  d <- data.frame(
    grp = factor(df[[group_col]], levels = group_levels),
    val = as.numeric(df[[val_col]])
  )
  d <- d[!is.na(d$grp) & is.finite(d$val), , drop = FALSE]

  # Auto-guard notch when any group has small n or notch exceeds IQR hinges
  min_n <- min(table(d$grp))
  notch_safe <- all(tapply(d$val, d$grp, function(v) {
    qs <- quantile(v, probs = c(0.25, 0.50, 0.75), na.rm = TRUE)
    half <- 1.58 * (qs[3] - qs[1]) / sqrt(length(v))
    (qs[2] - half >= qs[1]) && (qs[2] + half <= qs[3])
  }))
  use_notch <- isTRUE(notched) && (min_n >= 12) && isTRUE(notch_safe)

  y_max <- max(d$val, na.rm = TRUE)
  y_min <- min(d$val, na.rm = TRUE)
  y_span <- max(y_max - y_min, 1e-3)
  brk_y  <- y_max + 0.08 * y_span
  star_y <- if (isTRUE(closed_box)) y_max + 0.07 * y_span else y_max + 0.13 * y_span
  y_top  <- if (isTRUE(closed_box)) y_max + 0.22 * y_span else y_max + 0.24 * y_span

  k <- length(group_levels)
  x_lab_use <- if (!is.null(cohort_label)) cohort_label else NULL

  p <- ggplot(d, aes(x = grp, y = val)) +
    geom_violin(aes(fill = grp), colour = NA, alpha = 0.88, width = 0.80, trim = TRUE, scale = "width") +
    scale_fill_manual(values = violin_pal, guide = "none") +
    ggnewscale::new_scale_fill() +
    geom_boxplot(
      aes(fill = grp),
      width = 0.34,
      notch = use_notch,
      notchwidth = 0.55,
      outlier.shape = NA,
      colour = INK_BLACK,
      linewidth = LWD_BOX_THICK
    ) +
    scale_fill_manual(values = box_pal, guide = "none")

  if (!isTRUE(closed_box)) {
    p <- p + annotate("segment", x = 1, xend = k, y = brk_y, yend = brk_y, colour = INK_BLACK, linewidth = 0.55)
  }

  base_th <- if (isTRUE(closed_box)) theme_sun_box() else theme_sun_classic()
  # Generous left+top margin on no-y-title cards prevents any panel letter (e.g. 'H') from touching y-ticks
  left_m <- if (isTRUE(show_y_title)) 6 else 16

  p <- p +
    annotate(
      "text",
      x = (1 + k) / 2, y = star_y,
      label = star_label,
      size = ifelse(star_label %in% c("ns", "#"), 8.8, 11.0) / ggplot2::.pt,
      fontface = ifelse(star_label %in% c("ns", "#"), "plain", "bold"),
      colour = INK_BLACK,
      vjust = 0
    ) +
    scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.04, 0.02))) +
    coord_cartesian(ylim = c(y_min - 0.05 * y_span, y_top), clip = "off") +
    labs(
      title = top_title,
      x = x_lab_use,
      y = if (show_y_title) y_lab else NULL
    ) +
    base_th +
    theme(
      axis.text.x  = element_text(size = 8.4, colour = INK_BLACK, margin = margin(t = 2)),
      axis.title.x = element_text(size = 9.0, colour = INK_BLACK, margin = margin(t = 6)),
      plot.title   = element_text(size = 10.2, colour = INK_BLACK, hjust = 0.5, margin = margin(b = 3)),
      plot.margin  = margin(13, 5, 4, left_m)
    )
  p
}

# ------------------------------------------------------------------------------
# Primitive 2B: Raincloud Split Half-Violin + Box + Left Jitter (Fig 1J-L)
# Locks exact panel box width/height via gtable (<= 0.1% parity across 1J, 1K, 1L)
# ------------------------------------------------------------------------------
prim_raincloud_split <- function(
  df, cluster_col, val_col, star_label,
  x_lab, y_lab = "ssGSEA z-score",
  show_y_title = TRUE,
  show_legend = FALSE,
  lock_panel_w_pt = 92.0,
  lock_panel_h_pt = 138.0
) {
  suppressPackageStartupMessages({
    library(gghalves)
    library(grid)
  })
  d <- data.frame(
    cluster = factor(df[[cluster_col]], levels = c("MBC1", "MBC2")),
    val     = as.numeric(df[[val_col]])
  )
  d <- d[!is.na(d$cluster) & is.finite(d$val), , drop = FALSE]
  set.seed(42)
  d$x_num <- as.numeric(d$cluster)
  d$x_jit <- d$x_num - 0.24 + runif(nrow(d), -0.09, 0.09)

  p <- ggplot(d, aes(x = cluster, y = val)) +
    gghalves::geom_half_violin(
      aes(fill = cluster),
      side = "r",
      position = position_nudge(x = 0.07),
      colour = NA,
      alpha = 0.38,
      width = 0.64,
      trim = TRUE,
      show.legend = FALSE
    ) +
    geom_point(
      aes(x = x_jit, y = val, colour = cluster),
      size = RAIN_PT_SIZE,
      alpha = 0.88,
      shape = 16,
      show.legend = FALSE
    ) +
    geom_boxplot(
      aes(fill = cluster),
      width = 0.16,
      position = position_nudge(x = 0.02),
      colour = INK_BLACK,
      linewidth = 0.50,
      outlier.colour = INK_BLACK,
      outlier.size = RAIN_PT_SIZE,
      outlier.shape = 16,
      show.legend = show_legend
    ) +
    scale_fill_manual(values = PAL_MBC_RAIN, name = NULL) +
    scale_colour_manual(values = PAL_MBC_RAIN, guide = "none") +
    scale_x_discrete(expand = expansion(add = c(0.58, 0.55))) +
    scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.05, 0.06))) +
    labs(title = star_label, x = x_lab, y = if (show_y_title) y_lab else NULL) +
    theme_sun_box() +
    theme(
      axis.text.x  = element_blank(),
      axis.ticks.x = element_blank(),
      plot.title   = element_text(size = 11.2, face = "bold", colour = INK_BLACK, hjust = 0.5, margin = margin(b = 2)),
      legend.position = if (show_legend) "right" else "none",
      legend.key.height = unit(13, "pt"),
      legend.key.width  = unit(11, "pt"),
      legend.text = element_text(size = 9.0, colour = INK_BLACK),
      plot.margin = margin(4, 3, 4, 3)
    )

  if (!is.null(lock_panel_w_pt)) {
    draw_fn <- function() {
      gt <- ggplot2::ggplotGrob(p)
      p_idx <- which(gt$layout$name == "panel")
      p_col <- gt$layout$l[p_idx[1]]
      p_row <- gt$layout$t[p_idx[1]]
      gt$widths[p_col]  <- grid::unit(lock_panel_w_pt, "pt")
      if (!is.null(lock_panel_h_pt)) {
        gt$heights[p_row] <- grid::unit(lock_panel_h_pt, "pt")
      }
      grid::grid.draw(gt)
    }
    return(draw_fn)
  }
  p
}

# ------------------------------------------------------------------------------
# Primitive 3: ConsensusClusterPlus / ComplexHeatmap Square Matrix (Fig 1C & Proto 3)
# ------------------------------------------------------------------------------
prim_consensus_heatmap <- function(
  mat, hclust_obj, cluster_vec,
  width_mm = 48.0, height_mm = 48.0,
  bottom_title = "Consensus matrix k=2",
  show_colorbar = FALSE,
  colorbar_title = "Consensus"
) {
  suppressPackageStartupMessages({
    library(ComplexHeatmap)
    library(circlize)
    library(grid)
  })
  # Orient exactly like ConsensusClusterPlus::image():
  # Columns left->right = MBC1 (green) then MBC2 (red); Rows bottom->top = MBC1 then MBC2
  # so MBC1 block sits bottom-left and MBC2 block sits top-right (1:1 with original Fig 1C).
  ord_raw <- hclust_obj$order
  cl_raw  <- as.character(cluster_vec[ord_raw])
  if (mean(which(cl_raw == "MBC1")) > mean(which(cl_raw == "MBC2"))) {
    hclust_use <- stats::as.hclust(rev(stats::as.dendrogram(hclust_obj)))
  } else {
    hclust_use <- hclust_obj
  }
  ord <- hclust_use$order
  cl_ord <- as.character(cluster_vec[ord])
  idx1 <- which(cl_ord == "MBC1")
  idx2 <- which(cl_ord == "MBC2")
  n <- nrow(mat)

  # Reverse row order by rev(ord) so row n (bottom) is sample ord[1] (MBC1) and row 1 (top) is ord[n] (MBC2).
  # Do NOT pre-permute columns: ComplexHeatmap applies dend_col ONCE to both mat columns and ha_top!
  mat_plot <- mat[rev(ord), , drop = FALSE]
  dend_col <- stats::as.dendrogram(hclust_use)

  ha_top <- HeatmapAnnotation(
    Cluster = cluster_vec,
    col = list(Cluster = PAL_MBC),
    show_annotation_name = FALSE,
    show_legend = FALSE,
    simple_anno_size = unit(2.6, "mm"),
    gap = unit(0.6, "mm")
  )

  col_fun <- circlize::colorRamp2(c(0, 0.5, 1), PAL_CONSENSUS_GRAD)

  ht <- Heatmap(
    mat_plot,
    name = "consensus",
    col = col_fun,
    cluster_rows = FALSE,
    cluster_columns = dend_col,
    column_dend_reorder = FALSE,
    show_row_dend = FALSE,
    show_column_dend = TRUE,
    column_dend_height = unit(9.5, "mm"),
    column_dend_gp = gpar(col = INK_BLACK, lwd = 0.55),
    top_annotation = ha_top,
    show_row_names = FALSE,
    show_column_names = FALSE,
    show_heatmap_legend = FALSE,
    border = FALSE,
    use_raster = TRUE,
    raster_quality = 4,
    width  = unit(width_mm, "mm"),
    height = unit(height_mm, "mm"),
    column_title = bottom_title,
    column_title_side = "bottom",
    column_title_gp = gpar(fontsize = 9.8, col = INK_BLACK, fontfamily = FONT_FAMILY)
  )

  draw_fn <- function() {
    top_pad <- if (show_colorbar) 13 else 2
    draw(ht, padding = unit(c(2, 2, top_pad, 2), "mm"))
    decorate_heatmap_body("consensus", {
      # Column 1..n runs left->right (x = 0..1); Row 1..n is reversed so sample i sits at y = i/n from bottom!
      draw_block <- function(idx, label_txt, label_col) {
        if (length(idx) == 0) return()
        i0 <- min(idx); i1 <- max(idx)
        x0 <- (i0 - 1) / n; x1 <- i1 / n
        y0 <- (i0 - 1) / n; y1 <- i1 / n
        grid.rect(
          x = (x0 + x1) / 2, y = (y0 + y1) / 2,
          width = x1 - x0, height = y1 - y0,
          gp = gpar(fill = NA, col = INK_BLACK, lwd = 2.4)
        )
        grid.text(
          label = label_txt,
          x = (x0 + x1) / 2, y = (y0 + y1) / 2,
          gp = gpar(col = label_col, fontsize = 10.5, fontface = "bold", fontfamily = FONT_FAMILY)
        )
      }
      draw_block(idx1, "MBC1", PAL_MBC["MBC1"])
      draw_block(idx2, "MBC2", PAL_MBC["MBC2"])

      if (show_colorbar) {
        lgd <- Legend(
          col_fun = col_fun, title = NULL, direction = "horizontal",
          at = c(0, 0.5, 1), labels = c("0", "0.5", "1"),
          legend_width = unit(28, "mm"), grid_height = unit(3.0, "mm"),
          border = INK_BLACK,
          labels_gp = gpar(fontsize = 8.0, col = INK_BLACK)
        )
        pushViewport(viewport(x = unit(0.5, "npc"), y = unit(1, "npc") + unit(18.5, "mm"),
                              width = unit(28, "mm"), height = unit(6, "mm"), clip = "off"))
        draw(lgd, x = unit(0.5, "npc"), y = unit(0.5, "npc"), just = c("center", "center"))
        grid.text(colorbar_title, x = unit(-2.2, "mm"), y = unit(0.5, "npc"),
                  just = c("right", "center"), gp = gpar(fontsize = 8.4, col = INK_BLACK, fontface = "bold"))
        popViewport()
      }
    })
  }
  draw_fn
}

# ------------------------------------------------------------------------------
# Primitive 4A: Validation ROC Curve with 95% CI Ribbon (Fig 3D-F)
# ------------------------------------------------------------------------------
prim_roc_ci_panel <- function(
  roc_df, emp_roc_df, auc_val, ci_low, ci_high,
  title_txt,
  show_y_title = TRUE
) {
  d_ci  <- roc_df[order(-roc_df$specificity, roc_df$sensitivity), , drop = FALSE]
  d_emp <- emp_roc_df[order(-emp_roc_df$specificity, emp_roc_df$sensitivity), , drop = FALSE]
  auc_label <- sprintf("AUC = %.3f\n95%% CI: %.3f - %.3f", auc_val, ci_low, ci_high)

  ggplot() +
    annotate("segment", x = 1, y = 0, xend = 0, yend = 1,
             colour = PAL_ROC_DIAG, linewidth = LWD_DIAG) +
    geom_ribbon(
      data = d_ci,
      aes(x = specificity, ymin = ci_sens_low, ymax = ci_sens_high),
      fill = PAL_ROC_CI_FILL, colour = PAL_ROC_CI_EDGE,
      linewidth = 0.42, alpha = 0.88
    ) +
    geom_path(
      data = d_emp,
      aes(x = specificity, y = sensitivity),
      colour = INK_BLACK, linewidth = LWD_ROC
    ) +
    annotate(
      "text",
      x = 0.03, y = 0.05,
      label = auc_label,
      hjust = 1, vjust = 0,
      size = 11.0 / ggplot2::.pt,
      colour = INK_BLACK,
      lineheight = 1.22
    ) +
    scale_x_reverse(limits = c(1.02, -0.02), breaks = seq(1.0, 0.0, by = -0.2),
                    labels = sprintf("%.1f", seq(1.0, 0.0, by = -0.2)), expand = c(0, 0)) +
    scale_y_continuous(limits = c(-0.02, 1.02), breaks = seq(0.0, 1.0, by = 0.2),
                       labels = sprintf("%.1f", seq(0.0, 1.0, by = 0.2)), expand = c(0, 0)) +
    coord_equal() +
    labs(title = title_txt, x = "Specificity", y = if (show_y_title) "Sensitivity" else NULL) +
    theme_sun_box() +
    theme(
      axis.title = element_text(colour = INK_BLACK, size = 13.4),
      axis.text  = element_text(colour = INK_BLACK, size = 10.8),
      plot.title = element_text(size = 11.4, colour = INK_BLACK, hjust = 0.5, margin = margin(b = 4)),
      plot.margin = margin(5, 6, 5, 5)
    )
}

# ------------------------------------------------------------------------------
# Primitive 4B: KM Survival Curve + Risk Table (Prototype 4 & Wave 4 Fig 9B-D)
# ------------------------------------------------------------------------------
prim_km_risktable <- function(
  surv_fit_obj, p_val_frozen,
  title_txt = "Survival Stratification",
  palette = c("#2967A4", "#DB123C"),
  legend_labs = c("Low risk", "High risk")
) {
  suppressPackageStartupMessages({
    library(survminer)
    library(survival)
  })
  # Render from pre-fit survfit object; p-value strictly passed from frozen table (no re-testing)
  p_txt <- fmt_p_display(p_val_frozen)
  g <- survminer::ggsurvplot(
    surv_fit_obj,
    pval = p_txt,
    pval.size = 3.2,
    pval.coord = c(0.05 * max(surv_fit_obj$time, na.rm = TRUE), 0.14),
    conf.int = FALSE,
    risk.table = TRUE,
    risk.table.height = 0.28,
    risk.table.y.text.col = TRUE,
    risk.table.y.text = FALSE,
    risk.table.fontsize = 3.0,
    palette = palette,
    legend.labs = legend_labs,
    legend.title = "",
    legend = c(0.76, 0.86),
    size = 0.85,
    censor.size = 2.6,
    xlab = "Time (months)",
    ylab = "Overall survival probability",
    title = title_txt,
    ggtheme = theme_sun_classic()
  )
  g
}

# ------------------------------------------------------------------------------
# Primitive 5: Horizontal Comparator AUC Bar + 95% CI Errorbar (Fig 3G-I)
# ------------------------------------------------------------------------------
prim_comparator_bar_ci <- function(df, title_txt) {
  feat_order <- rev(c("GMM-LR model", "ECM assembly", "Fibroblast activation", "HSC abundance"))
  d <- df
  d$feature <- factor(d$feature, levels = feat_order)
  d$y_num   <- as.numeric(d$feature)
  d$fill_key <- ifelse(as.character(d$feature) == "GMM-LR model", "GMM-LR model", "other")
  d$auc_txt <- sprintf("%.3f", d$auc)
  d$label_x <- pmin(pmax(d$ci_high, d$auc) + 0.028, 1.03)

  ggplot(d, aes(y = y_num)) +
    geom_vline(xintercept = 0.5, linetype = "dashed", colour = INK_GREY, linewidth = 0.50) +
    geom_rect(
      aes(xmin = 0.40, xmax = pmax(auc, 0.405), ymin = y_num - 0.31, ymax = y_num + 0.31, fill = fill_key),
      colour = INK_BLACK,
      linewidth = 0.72
    ) +
    geom_segment(
      aes(x = pmax(ci_low, 0.40), xend = pmin(ci_high, 1.00), y = y_num, yend = y_num),
      colour = INK_BLACK,
      linewidth = LWD_ERRBAR
    ) +
    geom_text(
      aes(x = label_x, y = y_num, label = auc_txt),
      hjust = 0,
      size = 8.6 / ggplot2::.pt,
      fontface = "bold",
      colour = INK_BLACK
    ) +
    scale_fill_manual(values = PAL_COMP_BAR, guide = "none") +
    scale_y_continuous(
      breaks = seq_along(feat_order),
      labels = feat_order,
      limits = c(0.45, length(feat_order) + 0.55),
      expand = c(0, 0)
    ) +
    scale_x_continuous(
      breaks = c(0.4, 0.6, 0.8, 1.0),
      labels = c("0.4", "0.6", "0.8", "1.0"),
      expand = c(0, 0)
    ) +
    coord_cartesian(xlim = c(0.40, 1.18), clip = "off") +
    labs(title = title_txt, x = "AUC", y = NULL) +
    theme_sun_classic() +
    theme(
      axis.line.y  = element_line(colour = INK_BLACK, linewidth = 0.72),
      axis.ticks.y = element_blank(),
      axis.text.y  = element_text(size = 8.8, colour = INK_BLACK, hjust = 1, margin = margin(r = 4)),
      axis.text.x  = element_text(size = 8.6, colour = INK_BLACK),
      axis.title.x = element_text(size = 9.0, colour = INK_BLACK, hjust = 0.0),
      plot.title   = element_text(size = 10.2, colour = INK_BLACK, hjust = 0.5, margin = margin(b = 5)),
      plot.margin  = margin(5, 10, 4, 4)
    )
}
