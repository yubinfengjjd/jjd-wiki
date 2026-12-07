# ==============================================================================
# src/primitives_wave4.R — Wave 4 (Fig 9-10) Isolated Reusable Visual Primitives
# Strict Plan A decoupling: ZERO statistical tests, ZERO on-the-fly fitting/KDE.
# ==============================================================================
if (!exists("PAPER_ROOT", envir = .GlobalEnv)) {
  stop("Source src/theme_tokens.R and src/theme_tokens_wave4.R first")
}

# Format p-value cleanly with true minus & scientific notation
fmt_p_w4 <- function(p) {
  if (is.na(p)) return("NA")
  if (p == 0 || p < 1e-300) return("p < 1e\u2212300")
  if (p < 1e-3) return(fmt_minus(sprintf("p = %.2e", p)))
  sprintf("p = %.3f", p)
}

# ------------------------------------------------------------------------------
# Wave 4 Prim A: Equal-Frame Cohort Survival Card (Fig 9B, 9C, 9D)
# Left: Track A GBM risk-score rank scatter with frozen training-locked cutpoint
#       (cp_raw = -0.036991, zero external rescaling, zero on-the-fly maxstat).
# Right: Native survminer::ggsurvplot() consuming frozen survfit (sf_locked)
#        + clean risk table underneath. Both sub-boxes locked identically across 9B/C/D.
# ------------------------------------------------------------------------------
prim_fig09_survival_card <- function(scores_df, diag_row, sf_obj, card_title) {
  suppressPackageStartupMessages({
    library(survival)
    library(survminer)
    library(grid)
  })

  # Left panel: ordered GBM risk score vs patient rank with frozen locked cutpoint
  df_l <- scores_df[order(scores_df$risk_score), , drop = FALSE]
  df_l$rank_idx <- seq_len(nrow(df_l))
  df_l$risk_group_train_locked <- factor(df_l$risk_group_train_locked, levels = c("RS-low", "RS-high"))
  cp_raw <- diag_row$cutpoint_train_locked_raw[1]
  n_low  <- diag_row$n_low_locked[1]
  n_high <- diag_row$n_high_locked[1]
  x_rng  <- range(df_l$risk_score, na.rm = TRUE)
  y_max  <- nrow(df_l)

  p_left <- ggplot(df_l, aes(x = risk_score, y = rank_idx, colour = risk_group_train_locked)) +
    geom_vline(xintercept = cp_raw, linetype = "dashed", colour = INK_BLACK, linewidth = 0.58) +
    geom_point(size = 1.05, alpha = 0.85, shape = 16) +
    annotate(
      "text",
      x = cp_raw + 0.04 * diff(x_rng),
      y = 0.14 * y_max,
      label = fmt_minus(sprintf("Locked cutpoint:\n%.3f", cp_raw)),
      hjust = 0, vjust = 0, size = 6.5 / ggplot2::.pt, colour = INK_BLACK, lineheight = 1.05
    ) +
    scale_colour_manual(
      values = PAL_9_RISK,
      labels = c("RS-low" = "low", "RS-high" = "high"),
      name = "Risk score"
    ) +
    scale_x_continuous(labels = fmt_num_axis(1), breaks = pretty(x_rng, n = 4)) +
    scale_y_continuous(breaks = pretty(c(0, y_max), n = 4), labels = fmt_num_axis()) +
    labs(title = "Training-Locked Risk Cutpoint", x = "GBM risk score", y = "Patient rank") +
    theme_sun_classic() +
    theme(
      plot.title   = element_text(size = 7.6, colour = INK_BLACK, hjust = 0.5, margin = margin(b = 2)),
      axis.title   = element_text(size = 7.4, colour = INK_BLACK),
      axis.text    = element_text(size = 6.6, colour = INK_BLACK),
      legend.position = "right",
      legend.title = element_text(size = 6.8, colour = INK_BLACK),
      legend.text  = element_text(size = 6.5, colour = INK_BLACK),
      legend.key.size = unit(8, "pt"),
      legend.margin = margin(0, 0, 0, -4),
      plot.margin  = margin(6, 2, 4, 6)
    )

  # Right panel: Native survminer::ggsurvplot() consuming frozen sf_locked directly
  # Note strata order in sf_obj: c("g_locked=RS-high", "g_locked=RS-low")
  st_names <- names(sf_obj$strata)
  pal_ord <- ifelse(grepl("RS-low", st_names), PAL_9_RISK["RS-low"], PAL_9_RISK["RS-high"])
  lbl_ord <- ifelse(
    grepl("RS-low", st_names),
    sprintf("RS-low (n = %d)", n_low),
    sprintf("RS-high (n = %d)", n_high)
  )
  # Exact shared x-axis coordinate system between KM curve and risk table (<= 0.5 pt column alignment)
  max_t <- max(sf_obj$time, na.rm = TRUE)
  brk_t <- if (max_t > 90) 30 else 20
  brks_x <- seq(0, max_t, by = brk_t)
  x_lim  <- c(0, max(max_t, max(brks_x)) * 1.03)
  x_exp  <- c(0.06, 0.04)

  # Original paper pure-whitespace transparent legend anchors (zero curve/censor overlap):
  # GSE14520 (9B) & LIRI-JP (9D): curves stay upper -> bottom-right; TCGA-LIHC (9C): curves drop -> top-right
  leg_pos <- if (grepl("TCGA", card_title, ignore.case = TRUE)) c(0.75, 0.88) else c(0.75, 0.16)

  km_df <- data.frame(
    tm       = scores_df$os_time_months,
    ev       = scores_df$os_event,
    g_locked = scores_df$risk_group_train_locked,
    stringsAsFactors = FALSE
  )

  gsp <- suppressWarnings(survminer::ggsurvplot(
    fit          = sf_obj,
    data         = km_df,
    palette      = unname(pal_ord),
    legend.labs  = lbl_ord,
    legend.title = "",
    pval         = FALSE,
    conf.int     = FALSE,
    censor.shape = 3,
    censor.size  = 1.9,
    size         = 0.85,
    break.time.by = brk_t,
    risk.table   = TRUE,
    risk.table.y.text = TRUE,
    risk.table.y.text.col = FALSE,
    risk.table.title = NULL,
    fontsize     = 2.15,
    tables.theme = theme_cleantable(),
    ggtheme      = theme_sun_classic()
  ))

  p_km <- gsp$plot +
    annotate(
      "text", x = 0.02 * x_lim[2], y = 0.08,
      label = sprintf("Log-rank\n%s", fmt_p_w4(diag_row$logrank_p_train_locked[1])),
      hjust = 0, vjust = 0, size = 6.8 / ggplot2::.pt, colour = INK_BLACK, lineheight = 1.08
    ) +
    scale_y_continuous(breaks = seq(0, 1, 0.25), labels = fmt_num_axis(2), expand = c(0.01, 0.01)) +
    scale_x_continuous(breaks = brks_x, expand = x_exp) +
    coord_cartesian(xlim = x_lim, ylim = c(0, 1.02), clip = "on") +
    labs(x = "Time (months)", y = "Survival probability") +
    guides(colour = guide_legend(reverse = grepl("RS-high", st_names[1]))) +
    theme(
      axis.title   = element_text(size = 7.4, colour = INK_BLACK),
      axis.text    = element_text(size = 6.6, colour = INK_BLACK),
      legend.position   = leg_pos,
      legend.background = element_rect(fill = NA, colour = NA),
      legend.key        = element_rect(fill = NA, colour = NA),
      legend.key.height = unit(7.5, "pt"),
      legend.key.width  = unit(11, "pt"),
      legend.text  = element_text(size = 6.3, face = "bold", colour = INK_BLACK),
      plot.margin  = margin(6, 6, 1, 6)
    )

  # Restrict gsp$table$data AND all layer$data (geom_text layer holds its own copy) to displayed breaks
  gsp$table$data <- gsp$table$data[gsp$table$data$time <= max(brks_x) + 1e-6, , drop = FALSE]
  for (li in seq_along(gsp$table$layers)) {
    ld <- gsp$table$layers[[li]]$data
    if (is.data.frame(ld) && "time" %in% names(ld)) {
      gsp$table$layers[[li]]$data <- ld[ld$time <= max(brks_x) + 1e-6, , drop = FALSE]
    }
  }

  p_rt <- gsp$table +
    scale_y_discrete(labels = rev(ifelse(grepl("RS-low", st_names), "RS-low", "RS-high"))) +
    scale_x_continuous(breaks = brks_x, expand = x_exp) +
    coord_cartesian(xlim = x_lim, clip = "off") +
    labs(x = NULL, y = NULL) +
    theme(
      axis.text.y = element_text(size = 6.0, face = "bold", colour = INK_BLACK, margin = margin(r = 4)),
      axis.text.x = element_blank(),
      axis.ticks  = element_blank(),
      plot.title  = element_blank(),
      plot.margin = margin(0, 6, 3, 6)
    )

  gt_l  <- ggplot2::ggplotGrob(p_left)
  gt_km <- ggplot2::ggplotGrob(p_km)
  gt_rt <- ggplot2::ggplotGrob(p_rt)

  # Lock IDENTICAL exact vector plot-box widths & heights across 9B, 9C, 9D (0.00% <= 1%)
  il <- which(gt_l$layout$name == "panel")[1]
  gt_l$widths[gt_l$layout$l[il]]  <- grid::unit(108.0, "pt")
  gt_l$heights[gt_l$layout$t[il]] <- grid::unit(102.0, "pt")

  ik <- which(gt_km$layout$name == "panel")[1]
  gt_km$widths[gt_km$layout$l[ik]]  <- grid::unit(146.0, "pt")
  gt_km$heights[gt_km$layout$t[ik]] <- grid::unit(94.0, "pt")

  ir <- which(gt_rt$layout$name == "panel")[1]
  gt_rt$heights[gt_rt$layout$t[ir]] <- grid::unit(22.0, "pt")
  # Lock ALL gtable column widths of risk table identically to KM curve (0.00 pt x-axis drift)
  gt_rt$widths <- gt_km$widths

  draw_fn <- function() {
    # Bold header above outer frame (shifted right of panel letter B/C/D)
    grid.text(card_title, x = 0.52, y = 0.945,
              gp = gpar(fontsize = 9.0, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY))
    # Crisp closed outer card rectangle matching original Fig 9B-D
    grid.rect(x = 0.51, y = 0.445, width = 0.97, height = 0.85,
              gp = gpar(fill = "white", col = INK_BLACK, lwd = 0.80))

    pushViewport(viewport(x = 0.255, y = 0.445, width = 0.45, height = 0.80))
    grid.draw(gt_l)
    popViewport()

    pushViewport(viewport(x = 0.735, y = 0.535, width = 0.50, height = 0.62))
    grid.draw(gt_km)
    popViewport()

    pushViewport(viewport(x = 0.735, y = 0.145, width = 0.50, height = 0.20))
    grid.draw(gt_rt)
    popViewport()
  }
  draw_fn
}
