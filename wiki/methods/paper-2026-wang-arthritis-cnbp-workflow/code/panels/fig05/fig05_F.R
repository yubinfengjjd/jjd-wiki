#!/usr/bin/env Rscript
# Fig 5F: Side-by-side green-header PsA Visium cards (GSM7146857 | GSM7146858)
# Binds data_small/s13_visium_spots_spatial_ssgsea.tsv.gz: Cell2location + MYC/ENO1 boxplots +
# Glucose metabolism (red) & Pyruvate metabolism (blue) spatial maps + bottom dual rainclouds.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(patchwork)
  library(cowplot)
})

root <- resolve_paper_root()
v <- fread(file.path(root, "data_small", "s13_visium_spots_spatial_ssgsea.tsv.gz"))

make_gene_box <- function(sub_dt, col_name, title_txt) {
  d <- sub_dt[grp %in% c("CNBP+ macrophage", "Other myeloid"), .(grp, val = get(col_name))]
  d <- d[is.finite(val)]
  d[, grp := factor(as.character(grp), levels = c("CNBP+ macrophage", "Other myeloid"))]
  wp <- suppressWarnings(wilcox.test(val ~ grp, data = d)$p.value)
  p_lbl <- fmt_p_expr(wp)
  xmax <- quantile(d$val, 0.99, na.rm = TRUE)
  if (!is.finite(xmax) || xmax <= 0) xmax <- max(d$val, na.rm = TRUE) + 0.1
  pal_b <- c("CNBP+ macrophage" = "#F4CA64", "Other myeloid" = "#83B4DC")

  ggplot(d, aes(x = grp, y = val, fill = grp)) +
    geom_boxplot(width = 0.56, outlier.shape = NA, colour = "#222222", linewidth = 0.38) +
    annotate("text", x = 1.50, y = xmax * 1.06, label = p_lbl, parse = TRUE, hjust = 0,
             family = JTM_FONT, size = 2.40, colour = "#111111") +
    scale_fill_manual(values = pal_b, guide = "none") +
    scale_y_continuous(breaks = pretty_breaks(n = 4)) +
    coord_flip(ylim = c(0, xmax * 1.50)) +
    labs(title = title_txt, x = NULL, y = NULL) +
    theme_jtm_box(base_size = 7.8) +
    theme(
      plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      axis.text.y = element_blank(),
      axis.ticks.y = element_blank(),
      axis.text.x = element_text(size = 7.2, face = "bold"),
      plot.margin = margin(2, 4, 2, 4)
    )
}

make_spatial_met <- function(sub_dt, col_name, title_txt, ramp_cols) {
  d <- copy(sub_dt[is.finite(get(col_name))])
  setorderv(d, col_name)
  q_cap <- quantile(d[[col_name]], c(0.02, 0.99), na.rm = TRUE)
  d[, vplot := pmin(pmax(get(col_name), q_cap[1]), q_cap[2])]
  # Exact horizontal Visium orientation (runs/visium_orientation_check.json): x = -spatial_y, y = -spatial_x
  d[, `:=`(x_plot = -spatial_y, y_plot = -spatial_x)]
  xr <- range(d$x_plot, na.rm = TRUE); yr <- range(d$y_plot, na.rm = TRUE)
  xc <- mean(xr); yc <- mean(yr)
  half_h <- max(diff(yr) * 0.54, (diff(xr) * 0.54) / 1.32)
  half_w <- half_h * 1.32
  ggplot(d, aes(x = x_plot, y = y_plot, colour = vplot)) +
    geom_point(size = 0.62, alpha = 0.95) +
    scale_colour_gradientn(
      colours = ramp_cols,
      breaks = pretty_breaks(n = 4),
      name = NULL,
      guide = guide_colorbar(
        barwidth = unit(2.5, "mm"),
        barheight = unit(18, "mm"),
        ticks.colour = "#111111",
        frame.colour = "#222222",
        frame.linewidth = 0.35
      )
    ) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h), expand = FALSE) +
    labs(title = title_txt) +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.6, hjust = 0.5, colour = "#111111", margin = margin(b = 1)),
      panel.border = element_rect(fill = NA, colour = "#222222", linewidth = 0.50),
      legend.position = "right",
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.2),
      legend.margin = margin(0, 2, 0, 2),
      plot.margin = margin(2, 2, 2, 4)
    )
}

make_raincloud <- function(sub_dt, col_name) {
  d <- sub_dt[grp %in% c("CNBP+ macrophage", "Other myeloid"), .(grp, val = get(col_name))]
  d <- d[is.finite(val)]
  d[, grp := factor(as.character(grp), levels = c("CNBP+ macrophage", "Other myeloid"))]
  wp <- suppressWarnings(wilcox.test(val ~ grp, data = d)$p.value)
  p_lbl <- fmt_p_expr(wp)
  xr <- quantile(d$val, c(0.005, 0.995), na.rm = TRUE)
  xspan <- max(diff(xr), 1e-4)
  pal_rc <- c("CNBP+ macrophage" = "#F4CA64", "Other myeloid" = "#73A9CE")

  ggplot(d, aes(x = 1, y = val)) +
    gghalves::geom_half_violin(data = d[grp == "Other myeloid"], aes(fill = grp), side = "r",
                               colour = "#2A5878", linewidth = 0.28, alpha = 0.78, trim = TRUE, scale = "width", width = 0.40) +
    gghalves::geom_half_violin(data = d[grp == "CNBP+ macrophage"], aes(fill = grp), side = "l",
                               colour = "#8F6A16", linewidth = 0.28, alpha = 0.80, trim = TRUE, scale = "width", width = 0.40) +
    geom_boxplot(data = d[grp == "Other myeloid"], aes(x = 1.07, y = val),
                 width = 0.10, outlier.shape = NA, fill = "white", colour = "#111111", linewidth = 0.34) +
    geom_boxplot(data = d[grp == "CNBP+ macrophage"], aes(x = 0.93, y = val),
                 width = 0.10, outlier.shape = NA, fill = "white", colour = "#111111", linewidth = 0.34) +
    annotate("text", x = 1.54, y = xr[1] + 0.26 * xspan, label = p_lbl, parse = TRUE,
             family = JTM_FONT, size = 2.55, colour = "#111111") +
    scale_fill_manual(values = pal_rc, guide = "none") +
    scale_x_continuous(limits = c(0.52, 1.72), expand = c(0, 0)) +
    scale_y_continuous(limits = c(xr[1] - 0.04 * xspan, xr[2] + 0.06 * xspan), breaks = pretty_breaks(n = 4)) +
    coord_flip() +
    labs(x = NULL, y = NULL) +
    theme_jtm_box(base_size = 7.8) +
    theme(
      axis.text.y = element_blank(),
      axis.ticks.y = element_blank(),
      axis.text.x = element_text(size = 7.2, face = "bold"),
      plot.margin = margin(2, 6, 3, 4)
    )
}

build_card <- function(slide_id) {
  sub <- copy(v[sample == slide_id])
  mye_sum <- sub$c2l_CNBP_pos_Mac + sub$c2l_Other_Myeloid
  mye_nod <- mye_sum > mean(mye_sum)
  m_cnbp  <- mean(sub$c2l_CNBP_pos_Mac[mye_nod])
  sub[, grp := ifelse(mye_nod & c2l_CNBP_pos_Mac > m_cnbp, "CNBP+ macrophage",
               ifelse(mye_nod, "Other myeloid", "Others"))]
  sub[, grp := factor(grp, levels = c("CNBP+ macrophage", "Other myeloid", "Others"))]

  lbl_c2l <- make_sup_expr_vec(c("CNBP+ macrophage", "Other myeloid", "Others"), bold_face = TRUE)
  names(lbl_c2l) <- c("CNBP+ macrophage", "Other myeloid", "Others")

  # Exact horizontal Visium orientation (runs/visium_orientation_check.json): x = -spatial_y, y = -spatial_x
  sub[, `:=`(x_plot = -spatial_y, y_plot = -spatial_x)]
  xr <- range(sub$x_plot, na.rm = TRUE); yr <- range(sub$y_plot, na.rm = TRUE)
  xc <- mean(xr); yc <- mean(yr)
  half_h <- max(diff(yr) * 0.54, (diff(xr) * 0.54) / 1.32)
  half_w <- half_h * 1.32

  p_c2l <- ggplot(sub, aes(x = x_plot, y = y_plot, colour = grp)) +
    geom_point(size = 0.88, alpha = 0.92) +
    scale_colour_manual(values = PAL_VISIUM_GROUP, labels = lbl_c2l, name = NULL) +
    guides(colour = guide_legend(override.aes = list(size = 2.6, shape = 15))) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h * 1.32), expand = FALSE) +
    theme_void(base_family = JTM_FONT) +
    theme(
      legend.position = c(0.24, 0.94),
      legend.key.height = unit(2.6, "mm"),
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.4, colour = "#111111"),
      legend.background = element_rect(fill = scales::alpha("white", 0.78), colour = NA),
      plot.margin = margin(2, 2, 2, 4)
    )

  p_myc  <- make_gene_box(sub, "expr_MYC",  "MYC expression")
  p_eno  <- make_gene_box(sub, "expr_ENO1", "ENO1 expression")
  p_glc  <- make_spatial_met(sub, "ssgsea_HALLMARK_GLYCOLYSIS", "Glucose metabolism",
                             c("#FAF3F0", "#E8B7AC", "#C86252", "#8C1D18"))
  p_pyr  <- make_spatial_met(sub, "ssgsea_REACTOME_PYRUVATE",   "Pyruvate metabolism",
                             c("#F0F5FA", "#B2CDE4", "#5C91BE", "#1B496F"))
  p_rc1  <- make_raincloud(sub, "ssgsea_HALLMARK_GLYCOLYSIS")
  p_rc2  <- make_raincloud(sub, "ssgsea_REACTOME_PYRUVATE")

  p_hdr <- ggplot() +
    annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "#358646", colour = NA) +
    annotate("text", x = 0.5, y = 0.5, label = slide_id, colour = "white",
             family = JTM_FONT, fontface = "bold", size = 3.8) +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void() +
    theme(plot.margin = margin(0, 0, 2, 0))

  top_row <- (p_c2l | (p_myc / p_eno)) + plot_layout(widths = c(0.60, 0.40))
  mid_row <- (p_glc | p_pyr) + plot_layout(widths = c(1, 1))
  bot_row <- (p_rc1 | p_rc2) + plot_layout(widths = c(1, 1))
  card_inner <- (p_hdr / top_row / mid_row / bot_row) + plot_layout(heights = c(0.065, 0.415, 0.340, 0.180))

  cowplot::ggdraw(card_inner) +
    theme(
      panel.border = element_rect(fill = NA, colour = "#2E7D41", linewidth = 1.15),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(3, 5, 3, 5)
    )
}

c1 <- build_card("GSM7146857")
c2 <- build_card("GSM7146858")

p_all <- (c1 | c2) + plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig05", "F", width_in = 12.50, height_in = 6.55)
