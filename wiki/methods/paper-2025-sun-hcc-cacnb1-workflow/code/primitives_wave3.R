# ==============================================================================
# src/primitives_wave3.R — Wave 3 (Fig 7-8) Isolated Reusable Visual Primitives
# Zero statistical hypothesis tests or on-the-fly density/model fitting (Plan A).
# ==============================================================================
if (!exists("PAPER_ROOT", envir = .GlobalEnv)) {
  stop("Source src/theme_tokens.R and src/theme_tokens_wave3.R first")
}

# ------------------------------------------------------------------------------
# Wave 3 Prim A: Thorsson 4-trait dashed-framed row (Fig 7O, 7P, 7Q)
# Pure geom_polygon() + geom_rect/segment consuming ONLY pre-frozen
# data_small/fig07oq_thorsson12_violin_density.tsv (ZERO geom_violin / StatYdensity).
# Generous y-padding + clip="on" guarantees 100% intact 4-sided borders on all 12 boxes.
# ------------------------------------------------------------------------------
prim_thorsson_4row <- function(dens_df, stats_df, group_id, row_title) {
  suppressPackageStartupMessages(library(grid))
  sub_st   <- stats_df[stats_df$trait_group == group_id, , drop = FALSE]
  tr_order <- sub_st$trait
  sub_d    <- dens_df[dens_df$trait_group == group_id & dens_df$trait %in% tr_order, , drop = FALSE]

  grobs <- lapply(seq_along(tr_order), function(i) {
    tr_nm <- tr_order[i]
    d_i   <- sub_d[sub_d$trait == tr_nm, , drop = FALSE]
    fdr_i <- sub_st$fdr[sub_st$trait == tr_nm][1]
    st_i  <- p_to_star(fdr_i, "ns")

    # Build symmetric violin polygons from pre-frozen density curves (x=1 low, x=2 high)
    half_w <- 0.36
    poly_list <- lapply(c("MBDS-low", "MBDS-high"), function(g) {
      dg <- d_i[d_i$mbds_group == g, , drop = FALSE]
      dg <- dg[order(dg$y), , drop = FALSE]
      xc <- if (g == "MBDS-low") 1.0 else 2.0
      lbl <- if (g == "MBDS-low") "low" else "high"
      data.frame(
        x   = c(xc - half_w * dg$scaled_width, rev(xc + half_w * dg$scaled_width)),
        y   = c(dg$y, rev(dg$y)),
        grp = lbl,
        stringsAsFactors = FALSE
      )
    })
    poly_df <- do.call(rbind, poly_list)

    # Boxplot geometry directly from frozen summary columns (zero on-the-fly quantile calc)
    box_list <- lapply(c("MBDS-low", "MBDS-high"), function(g) {
      dg <- d_i[d_i$mbds_group == g, , drop = FALSE][1, ]
      xc <- if (g == "MBDS-low") 1.0 else 2.0
      lbl <- if (g == "MBDS-low") "low" else "high"
      data.frame(
        x = xc, xmin = xc - 0.19, xmax = xc + 0.19,
        q25 = dg$q25, median = dg$median, q75 = dg$q75,
        w_lo = dg$whisker_low, w_hi = dg$whisker_high,
        grp = lbl, stringsAsFactors = FALSE
      )
    })
    box_df <- do.call(rbind, box_list)

    # Full frozen data span [y_min, y_max] with generous headroom -> zero tail overflow past border
    y_lo_all <- min(d_i$y_min, na.rm = TRUE)
    y_hi_all <- max(d_i$y_max, na.rm = TRUE)
    y_span   <- max(y_hi_all - y_lo_all, 1e-6)
    y_bot    <- y_lo_all - 0.06 * y_span
    y_top    <- y_hi_all + 0.08 * y_span

    p_i <- ggplot() +
      geom_polygon(data = poly_df, aes(x = x, y = y, group = grp, fill = grp),
                   alpha = 0.48, colour = NA, show.legend = FALSE) +
      geom_segment(data = box_df, aes(x = x, xend = x, y = w_lo, yend = q25),
                   colour = INK_BLACK, linewidth = 0.42) +
      geom_segment(data = box_df, aes(x = x, xend = x, y = q75, yend = w_hi),
                   colour = INK_BLACK, linewidth = 0.42) +
      geom_rect(data = box_df, aes(xmin = xmin, xmax = xmax, ymin = q25, ymax = q75, fill = grp),
                colour = INK_BLACK, linewidth = 0.42, show.legend = FALSE) +
      geom_segment(data = box_df, aes(x = xmin, xend = xmax, y = median, yend = median),
                   colour = INK_BLACK, linewidth = 0.85) +
      scale_fill_manual(values = c(low = "#2B6A99", high = "#E56B24"), guide = "none") +
      scale_x_continuous(limits = c(0.45, 2.55), breaks = c(1, 2), labels = c("low", "high"), expand = c(0, 0)) +
      scale_y_continuous(breaks = pretty(c(y_lo_all, y_hi_all), n = 4), labels = fmt_num_axis(), expand = c(0, 0)) +
      coord_cartesian(ylim = c(y_bot, y_top), clip = "on") +
      labs(title = st_i, x = NULL, y = tr_nm) +
      theme_sun_box() +
      theme(
        panel.border = element_rect(colour = INK_BLACK, fill = NA, linewidth = 0.65),
        plot.title   = element_text(size = 9.2, face = "bold", colour = INK_BLACK, hjust = 0.5, margin = margin(b = 1)),
        axis.title.y = element_text(size = 7.0, colour = INK_BLACK, margin = margin(r = 1)),
        axis.text.x  = element_text(size = 7.0, colour = INK_BLACK),
        axis.text.y  = element_text(size = 6.2, colour = INK_BLACK),
        plot.margin  = margin(2, 5, 2, 2)
      )
    gt <- ggplot2::ggplotGrob(p_i)
    p_idx <- which(gt$layout$name == "panel")[1]
    # Compact locked box so all 4 black borders + 5-digit y-ticks stay 100% inside each 0.24 viewport
    gt$widths[gt$layout$l[p_idx]]  <- grid::unit(36.0, "pt")
    gt$heights[gt$layout$t[p_idx]] <- grid::unit(70.0, "pt")
    gt
  })

  draw_fn <- function() {
    # Outer dashed frame offset down-right so panel letter O/P/Q never touches border
    grid.rect(x = 0.515, y = 0.48, width = 0.96, height = 0.92,
              gp = gpar(fill = "white", col = INK_BLACK, lty = "dashed", lwd = 0.70))
    grid.text(row_title, x = 0.515, y = 0.898,
              gp = gpar(fontsize = 8.6, col = INK_BLACK, fontfamily = FONT_FAMILY))
    xs <- c(0.155, 0.395, 0.635, 0.875)
    for (i in 1:4) {
      pushViewport(viewport(x = xs[i], y = 0.44, width = 0.24, height = 0.78))
      grid.draw(grobs[[i]])
      popViewport()
    }
  }
  draw_fn
}

# ------------------------------------------------------------------------------
# Wave 3 Prim B: CTRP Top-5 Lollipop Correlation Plot (Fig 8A & 8C)
# Rescaled bubble diameters matching 400-DPI original (~20.7% of x-axis on 8A, ~23.8% on 8C).
# ------------------------------------------------------------------------------
prim_ctrp_lollipop <- function(df_top5, reverse_x = FALSE, size_breaks = c(35, 38), size_range = c(4.2, 8.8)) {
  suppressPackageStartupMessages(library(grid))
  df_top5 <- df_top5[order(abs(df_top5$r), decreasing = TRUE), , drop = FALSE]
  df_top5$drug <- factor(df_top5$drug, levels = rev(df_top5$drug))
  df_top5$neglogp <- -log10(pmax(df_top5$p_value, 1e-300))

  p <- ggplot(df_top5, aes(x = r, y = drug)) +
    geom_segment(aes(x = 0, xend = r, y = drug, yend = drug),
                 linetype = "dashed", colour = "#444444", linewidth = 0.52) +
    geom_point(aes(size = neglogp), colour = "#1E74C9", shape = 16) +
    scale_size_continuous(
      range = size_range,
      breaks = size_breaks,
      name = expression(-log[10]*italic(P))
    ) +
    scale_x_continuous(
      trans = if (reverse_x) "reverse" else "identity",
      limits = if (reverse_x) c(0, -0.74) else c(0, 0.74),
      breaks = if (reverse_x) c(0.0, -0.3, -0.6) else c(0.0, 0.3, 0.6),
      labels = fmt_num_axis(1),
      expand = c(0.02, 0.02)
    ) +
    coord_cartesian(clip = "off") +
    labs(x = "Correlation coefficient", y = NULL) +
    theme_sun_classic() +
    theme(
      axis.line.y  = element_blank(),
      axis.ticks.y = element_blank(),
      axis.text.y  = element_text(size = 8.4, colour = INK_BLACK),
      axis.text.x  = element_text(size = 8.0, colour = INK_BLACK),
      axis.title.x = element_text(size = 8.8, colour = INK_BLACK),
      legend.position = "bottom",
      legend.title = element_text(size = 8.0, colour = INK_BLACK),
      legend.text  = element_text(size = 7.6, colour = INK_BLACK),
      legend.key.size = unit(16, "pt"),
      legend.margin = margin(-2, 0, 0, 0),
      plot.margin = margin(14, 12, 2, 4)
    )

  draw_fn <- function() {
    gt <- ggplot2::ggplotGrob(p)
    p_idx <- which(gt$layout$name == "panel")[1]
    gt$widths[gt$layout$l[p_idx]]  <- grid::unit(92.0, "pt")
    gt$heights[gt$layout$t[p_idx]] <- grid::unit(128.0, "pt")
    grid::grid.draw(gt)
  }
  draw_fn
}

# ------------------------------------------------------------------------------
# Wave 3 Prim C: CTRP Top-5 Estimated AUC Boxplot (Fig 8B & 8D)
# Locks BOTH rendered panel width (146 pt) AND height (126 pt) -> 0.00% drift <= 1%.
# ------------------------------------------------------------------------------
prim_ctrp_auc_box <- function(auc_df, corr_df, drug_list, leg_pos = c(0.76, 0.18)) {
  suppressPackageStartupMessages(library(grid))
  sub <- auc_df[auc_df$drug %in% drug_list, , drop = FALSE]
  sub$drug <- factor(sub$drug, levels = sort(drug_list))
  sub$mbds_group <- factor(sub$mbds_group, levels = c("MBDS-high", "MBDS-low"))

  st <- corr_df[corr_df$drug %in% drug_list, c("drug", "wilcox_fdr"), drop = FALSE]
  st$drug <- factor(st$drug, levels = sort(drug_list))
  st$star <- p_to_star(st$wilcox_fdr, "ns")

  y_rng <- range(sub$estimated_auc, na.rm = TRUE)
  y_top <- y_rng[2] + 0.14 * diff(y_rng)
  st$y  <- y_rng[2] + 0.06 * diff(y_rng)

  p <- ggplot(sub, aes(x = drug, y = estimated_auc, fill = mbds_group, colour = mbds_group)) +
    geom_boxplot(
      position = position_dodge(width = 0.72),
      width = 0.56, outlier.shape = NA, linewidth = 0.55
    ) +
    geom_text(
      data = st, aes(x = drug, y = y, label = star),
      inherit.aes = FALSE, fontface = "bold", size = 9.2 / ggplot2::.pt, colour = INK_BLACK
    ) +
    scale_fill_manual(values = PAL_CTRP_BLUE, name = NULL) +
    scale_colour_manual(values = c("MBDS-high" = "#124E8C", "MBDS-low" = "#3598C9"), name = NULL) +
    scale_y_continuous(labels = fmt_num_axis(1), expand = expansion(mult = c(0.05, 0.08))) +
    coord_cartesian(ylim = c(y_rng[1] - 0.06 * diff(y_rng), y_top)) +
    labs(x = NULL, y = "Estimated AUC") +
    theme_sun_classic() +
    theme(
      axis.text.x  = element_text(angle = 40, hjust = 1, vjust = 1, size = 8.0, colour = INK_BLACK),
      axis.text.y  = element_text(size = 8.0, colour = INK_BLACK),
      axis.title.y = element_text(size = 8.8, colour = INK_BLACK),
      legend.position = leg_pos,
      legend.background = element_rect(fill = alpha("white", 0.94), colour = INK_BLACK, linetype = "dashed", linewidth = 0.45),
      legend.key.height = unit(9, "pt"),
      legend.key.width  = unit(9, "pt"),
      legend.text = element_text(size = 7.4, colour = INK_BLACK),
      legend.margin = margin(2, 4, 2, 4),
      plot.margin = margin(14, 6, 2, 12)
    )

  draw_fn <- function() {
    gt <- ggplot2::ggplotGrob(p)
    p_idx <- which(gt$layout$name == "panel")[1]
    # Lock BOTH width and height so 8B & 8D have 0.00% plot-box drift (<= 1% hard contract)
    gt$widths[gt$layout$l[p_idx]]  <- grid::unit(146.0, "pt")
    gt$heights[gt$layout$t[p_idx]] <- grid::unit(126.0, "pt")
    grid::grid.draw(gt)
  }
  draw_fn
}
