#!/usr/bin/env Rscript
# SFig 8A: Compact 1x2 green-header PsA Visium metabolic cards (GSM7146858 primary SFig8A + GSM7146857 companion)
# Binds frozen data_small/s13_visium_spots_spatial_ssgsea.tsv.gz; horizontal orientation (x=-spatial_y, y=-spatial_x).
# Strict zero inline stat calls (descriptive MYC/ENO1 boxplots; SDY2213 RA slides excluded per Gate 1 Option B).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
  library(cowplot)
})

root <- resolve_paper_root()
v <- fread(file.path(root, "data_small", "s13_visium_spots_spatial_ssgsea.tsv.gz"))

make_gene_box <- function(sub_dt, col_name, ylab_txt) {
  d <- sub_dt[grp %in% c("CNBP+ macrophage", "Other myeloid"), .(grp, val = get(col_name))]
  d <- d[is.finite(val)]
  d[, grp := factor(as.character(grp), levels = c("CNBP+ macrophage", "Other myeloid"))]
  ymax <- quantile(d$val, 0.99, na.rm = TRUE)
  if (!is.finite(ymax) || ymax <= 0) ymax <- max(d$val, na.rm = TRUE) + 0.2
  pal_b <- c("CNBP+ macrophage" = "#F4CA64", "Other myeloid" = "#83B4DC")

  ggplot(d, aes(x = grp, y = val, fill = grp)) +
    geom_boxplot(width = 0.56, outlier.shape = NA, colour = "#222222", linewidth = 0.38) +
    scale_fill_manual(values = pal_b, guide = "none") +
    scale_y_continuous(limits = c(0, ymax * 1.15), breaks = pretty_breaks(n = 4)) +
    labs(x = NULL, y = ylab_txt) +
    theme_jtm_box(base_size = 7.6) +
    theme(
      axis.text.x = element_blank(),
      axis.ticks.x = element_blank(),
      axis.title.y = element_text(size = 7.8, face = "bold", margin = margin(r = 2)),
      axis.text.y = element_text(size = 7.2, face = "bold"),
      plot.margin = margin(2, 4, 2, 4)
    )
}

make_spatial_met <- function(sub_dt, col_name, title_txt, ramp_cols) {
  d <- copy(sub_dt[is.finite(get(col_name))])
  setorderv(d, col_name)
  q_cap <- quantile(d[[col_name]], c(0.02, 0.99), na.rm = TRUE)
  d[, vplot := pmin(pmax(get(col_name), q_cap[1]), q_cap[2])]
  d[, `:=`(x_plot = -spatial_y, y_plot = -spatial_x)]
  xr <- range(d$x_plot, na.rm = TRUE); yr <- range(d$y_plot, na.rm = TRUE)
  xc <- mean(xr); yc <- mean(yr)
  half_h <- max(diff(yr) * 0.54, (diff(xr) * 0.54) / 1.32)
  half_w <- half_h * 1.32

  ggplot(d, aes(x = x_plot, y = y_plot, colour = vplot)) +
    geom_point(size = 0.60, alpha = 0.95) +
    scale_colour_gradientn(
      colours = ramp_cols,
      breaks = pretty_breaks(n = 3),
      name = NULL,
      guide = guide_colorbar(
        direction = "horizontal",
        barwidth = unit(24, "mm"),
        barheight = unit(2.6, "mm"),
        ticks.colour = "#111111",
        frame.colour = "#222222",
        frame.linewidth = 0.35
      )
    ) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h), expand = FALSE) +
    labs(title = title_txt) +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.4, hjust = 0.5, colour = "#111111", margin = margin(b = 1)),
      legend.position = "top",
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.0),
      legend.margin = margin(0, 0, 1, 0),
      plot.margin = margin(2, 3, 2, 3)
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

  sub[, `:=`(x_plot = -spatial_y, y_plot = -spatial_x)]
  xr <- range(sub$x_plot, na.rm = TRUE); yr <- range(sub$y_plot, na.rm = TRUE)
  xc <- mean(xr); yc <- mean(yr)
  half_h <- max(diff(yr) * 0.54, (diff(xr) * 0.54) / 1.32)
  half_w <- half_h * 1.32

  p_c2l <- ggplot(sub, aes(x = x_plot, y = y_plot, colour = grp)) +
    geom_point(size = 0.78, alpha = 0.92) +
    scale_colour_manual(values = PAL_VISIUM_GROUP, labels = lbl_c2l, name = NULL) +
    guides(colour = guide_legend(override.aes = list(size = 2.4, shape = 15))) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h * 1.28), expand = FALSE) +
    theme_void(base_family = JTM_FONT) +
    theme(
      legend.position = c(0.24, 0.92),
      legend.key.height = unit(2.5, "mm"),
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.2, colour = "#111111"),
      legend.background = element_rect(fill = scales::alpha("white", 0.80), colour = NA),
      plot.margin = margin(2, 2, 2, 4)
    )

  p_myc <- make_gene_box(sub, "expr_MYC",  "MYC expression")
  p_eno <- make_gene_box(sub, "expr_ENO1", "ENO1 expression")

  p_glc <- make_spatial_met(sub, "ssgsea_HALLMARK_GLYCOLYSIS", "Glucose metabolism",
                            c("#FAF3F0", "#E8B7AC", "#C86252", "#8C1D18"))
  p_pyr <- make_spatial_met(sub, "ssgsea_REACTOME_PYRUVATE", "Pyruvate metabolism",
                            c("#F0F5FA", "#B2CDE4", "#5C91BE", "#1B496F"))

  p_hdr <- ggplot() +
    annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "#358646", colour = NA) +
    annotate("text", x = 0.5, y = 0.5, label = slide_id, colour = "white",
             family = JTM_FONT, fontface = "bold", size = 3.8) +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void() +
    theme(plot.margin = margin(0, 0, 2, 0))

  top_row <- (p_c2l | (p_myc / p_eno)) + plot_layout(widths = c(0.66, 0.34))
  bot_row <- (p_glc | p_pyr) + plot_layout(widths = c(1, 1))
  card_inner <- (p_hdr / top_row / bot_row) + plot_layout(heights = c(0.075, 0.525, 0.400))

  cowplot::ggdraw(card_inner) +
    theme(
      panel.border = element_rect(fill = NA, colour = "#2E7D41", linewidth = 1.10),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(3, 5, 3, 5)
    )
}

c1 <- build_card("GSM7146858")
c2 <- build_card("GSM7146857")

p_all <- (c1 | c2) + plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig08", "A", width_in = 12.28, height_in = 4.10)
