#!/usr/bin/env Rscript
# Fig 8A: Compact 1x2 side-by-side green-header PsA Visium cards (GSM7146857 | GSM7146858)
# Uses jtm_primitives.R::jtm_visium_orient_horiz() + plot_jtm_visium_card() for exact horizontal orientation
# (x_plot = -spatial_y, y_plot = -spatial_x, coord_fixed(1); runs/visium_orientation_check.json).
# Single-card aspect ~1.18:1; bottom-left ANXA1_FPR3 boxplot narrow vertical ~0.85:1.
# Strictly binds data_small/s13_visium_spots_c2l.tsv.gz + runs/s14_perm_1000_summary.json + data_small/st_perm_1000.rds
# with exact parent-set counts (198/309/882; 86/204/1078), diffs (+0.090793 / -0.115910), and honest non-significant perm P!
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "jtm_primitives.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(patchwork)
  library(cowplot)
})

root <- resolve_paper_root()
v <- fread(file.path(root, "data_small", "s13_visium_spots_c2l.tsv.gz"))
s14 <- jsonlite::fromJSON(file.path(root, "runs", "s14_perm_1000_summary.json"))
stopifnot(file.exists(file.path(root, "data_small", "st_perm_1000.rds")))

v[, anxa1_fpr3 := sqrt(pmax(expr_ANXA1, 0) * pmax(expr_FPR3, 0))]

make_c2l_abund_map <- function(sub_dt, col_name, title_expr, palette_cols) {
  d <- copy(sub_dt[is.finite(get(col_name))])
  setorderv(d, col_name)
  q_cap <- quantile(d[[col_name]], 0.99, na.rm = TRUE)
  if (!is.finite(q_cap) || q_cap <= 0) q_cap <- max(d[[col_name]], na.rm = TRUE) + 0.1
  d[, vplot := pmin(pmax(get(col_name), 0), q_cap)]

  plot_jtm_visium_card(
    spots_df    = d,
    x_col       = "x_plot",
    y_col       = "y_plot",
    fill_col    = "vplot",
    title       = title_expr,
    card_aspect = 1.38,
    bar_aspect  = 0.85,
    pt_size     = 0.56,
    orient_fn   = jtm_visium_orient_horiz,
    base_size   = 8.0
  ) +
    scale_colour_gradientn(
      colours = palette_cols,
      limits = c(0, q_cap),
      breaks = pretty_breaks(n = 4),
      name = NULL,
      guide = guide_colorbar(
        barwidth = unit(2.1, "mm"),
        barheight = unit(14, "mm"),
        ticks.colour = "#111111",
        frame.colour = "#222222",
        frame.linewidth = 0.35
      )
    ) +
    theme(
      legend.position = "right",
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 6.8),
      legend.margin = margin(0, 2, 0, 1),
      plot.margin = margin(1, 2, 2, 2)
    )
}

build_slide_card <- function(slide_id) {
  sub <- copy(v[sample == slide_id])
  pm  <- s14$anxa1_fpr3_3group_perm_1000[[slide_id]]

  # Author parent-set 3-group classification (###Cell2location.r:268-326)
  mye_sum <- sub$c2l_CNBP_pos_Mac + sub$c2l_Other_Myeloid
  tnk_sum <- sub$c2l_CD56pos_CD16neg_NK + sub$c2l_RGS10_pos_T + sub$c2l_Other_TNK
  mye_nod <- mye_sum > mean(mye_sum)
  tnk_nod <- tnk_sum > mean(tnk_sum)
  m_cnbp  <- mean(sub$c2l_CNBP_pos_Mac[mye_nod])
  m_nk    <- mean(sub$c2l_CD56pos_CD16neg_NK[tnk_nod])
  is_both <- mye_nod & tnk_nod & (sub$c2l_CNBP_pos_Mac > m_cnbp) & (sub$c2l_CD56pos_CD16neg_NK > m_nk)
  is_parent <- mye_nod & tnk_nod

  sub[, grp := ifelse(is_both, "CNBP+ macrophage & CD56+CD16- NK",
               ifelse(is_parent, "Other myeloid & NK", "Others"))]
  sub[, grp := factor(grp, levels = c("CNBP+ macrophage & CD56+CD16- NK", "Other myeloid & NK", "Others"))]

  obs_diff <- mean(sub[grp == "CNBP+ macrophage & CD56+CD16- NK"]$anxa1_fpr3, na.rm = TRUE) -
              mean(sub[grp == "Other myeloid & NK"]$anxa1_fpr3, na.rm = TRUE)
  cat(sprintf("[VERIFY 8A] %s: n=(%d,%d,%d), obs_diff=%.6f vs s14_json=%.6f\n",
              slide_id,
              sum(sub$grp == "CNBP+ macrophage & CD56+CD16- NK"),
              sum(sub$grp == "Other myeloid & NK"),
              sum(sub$grp == "Others"),
              obs_diff, pm$obs_anxa1_fpr3_diff_CD56Mye5_vs_MyeNK))
  stopifnot(
    sum(sub$grp == "CNBP+ macrophage & CD56+CD16- NK") == pm$n_CD56_Mye5,
    sum(sub$grp == "Other myeloid & NK") == pm$n_Mye_NK,
    sum(sub$grp == "Others") == pm$n_other,
    abs(obs_diff - pm$obs_anxa1_fpr3_diff_CD56Mye5_vs_MyeNK) < 1e-5
  )

  pal_coloc <- c(
    "CNBP+ macrophage & CD56+CD16- NK" = "#F4C2A1",
    "Other myeloid & NK"               = "#94BBE0",
    "Others"                           = "#B8DAB8"
  )
  lbl_coloc <- c(
    expression(bold("CNBP"^"+"*" macrophage & CD56"^"+"*"CD16"^"\u2212"*" NK")),
    expression(bold("Other myeloid & NK")),
    expression(bold("Others"))
  )

  sub_h <- jtm_visium_orient_horiz(sub)
  xr <- range(sub_h$x_plot, na.rm = TRUE); yr <- range(sub_h$y_plot, na.rm = TRUE)
  xc <- mean(xr); yc <- mean(yr)
  half_h <- max(diff(yr) * 0.54, (diff(xr) * 0.54) / 1.32)
  half_w <- half_h * 1.32

  p_coloc <- ggplot(sub_h, aes(x = x_plot, y = y_plot, colour = grp)) +
    geom_point(size = 0.85, alpha = 0.92) +
    scale_colour_manual(values = pal_coloc, labels = lbl_coloc, name = NULL) +
    guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.5, shape = 15))) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h), expand = FALSE) +
    theme_void(base_family = JTM_FONT) +
    theme(
      legend.position = "bottom",
      legend.key.height = unit(2.8, "mm"),
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.2, colour = "#111111"),
      legend.margin = margin(2, 0, 2, 0),
      plot.margin = margin(2, 3, 2, 3)
    )

  p_cnbp <- make_c2l_abund_map(sub, "c2l_CNBP_pos_Mac", expression(bold("CNBP"^"+"*" macrophage")),
                               c("#F7F1D8", "#F1D29C", "#E08758", "#B82B2B"))
  p_nk   <- make_c2l_abund_map(sub, "c2l_CD56pos_CD16neg_NK", expression(bold("CD56"^"+"*"CD16"^"\u2212"*" NK")),
                               c("#F7F1D8", "#F1D29C", "#E08758", "#B82B2B"))
  p_co   <- make_c2l_abund_map(sub, "anxa1_fpr3", "ANXA1_FPR3",
                               c("#4E2A7F", "#7E4A98", "#C85A6E", "#EE9B54", "#F8E374"))

  # Narrow vertical (~0.85:1) ANXA1_FPR3 boxplot matching Original Fig 8A with honest non-significant permutation P values
  d_box <- sub[grp %in% c("CNBP+ macrophage & CD56+CD16- NK", "Other myeloid & NK")]
  d_box[, grp := droplevels(grp)]
  y_cap <- quantile(d_box$anxa1_fpr3, 0.99, na.rm = TRUE)
  if (!is.finite(y_cap) || y_cap <= 0) y_cap <- max(d_box$anxa1_fpr3, na.rm = TRUE) + 0.2
  p_txt <- sprintf("Perm P = %.3f\nTorus P = %.3f\n(shifts=%d)",
                   pm$perm_1000_3group_std_p, pm$perm_1000_2d_toroidal_shift_p, pm$n_valid_torus_shifts)

  p_box <- ggplot(d_box, aes(x = grp, y = anxa1_fpr3, fill = grp)) +
    geom_boxplot(width = 0.56, outlier.shape = NA, colour = "#222222", linewidth = 0.45) +
    annotate("text", x = 1.5, y = y_cap * 1.18, label = p_txt,
             family = JTM_FONT, fontface = "bold", size = 2.15, lineheight = 0.88, colour = "#111111") +
    scale_fill_manual(values = pal_coloc[1:2], guide = "none") +
    scale_x_discrete(labels = c(sprintf("Co-loc\n(n=%d)", pm$n_CD56_Mye5),
                                sprintf("Mye_NK\n(n=%d)", pm$n_Mye_NK))) +
    scale_y_continuous(breaks = pretty_breaks(n = 4)) +
    coord_cartesian(ylim = c(0, y_cap * 1.42)) +
    labs(x = NULL, y = "ANXA1_FPR3") +
    theme_jtm_box(base_size = 8.0) +
    theme(
      aspect.ratio = 1.18,
      axis.title.y = element_text(size = 8.2, face = "bold"),
      axis.text.x  = element_text(size = 7.0, face = "bold", lineheight = 0.88),
      axis.text.y  = element_text(size = 7.4, face = "bold"),
      plot.margin = margin(2, 16, 4, 16)
    )

  p_hdr <- ggplot() +
    annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "#358646", colour = NA) +
    annotate("text", x = 0.5, y = 0.5, label = slide_id, colour = "white",
             family = JTM_FONT, fontface = "bold", size = 3.8) +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void() +
    theme(plot.margin = margin(0, 0, 2, 0))

  left_col  <- (p_coloc / p_box) + plot_layout(heights = c(0.57, 0.43))
  right_col <- (p_cnbp / p_nk / p_co) + plot_layout(heights = c(1, 1, 1))
  body_row  <- (left_col | right_col) + plot_layout(widths = c(0.53, 0.47))
  card_inner <- (p_hdr / body_row) + plot_layout(heights = c(0.068, 0.932))

  cowplot::ggdraw(card_inner) +
    theme(
      panel.border = element_rect(fill = NA, colour = "#2E7D41", linewidth = 1.15),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(3, 4, 3, 4)
    )
}

c1 <- build_slide_card("GSM7146857")
c2 <- build_slide_card("GSM7146858")

p_all <- (c1 | c2) + plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig08", "A", width_in = 12.50, height_in = 5.30)
