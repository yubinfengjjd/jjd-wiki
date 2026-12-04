#!/usr/bin/env Rscript
# Fig 4A (Plan A Full Backfill): Vertically stacked green-header PsA Visium slide cards (GSM7146857 atop GSM7146858)
# Directly binds data_small/s13_visium_spots_spatial_ssgsea.tsv.gz (2,757 spots, FULL genome-wide spatial ssGSEA!)
# Destroys bottom gap boxes -> renders REAL bottom raincloud/half-violin + boxplot comparisons of
# ssgsea_T_CELL_DIFF & ssgsea_MHC_CLASS_II_REACTOME (CNBP+ macrophage vs Other myeloid)!
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(png)
  library(gghalves)
  library(patchwork)
  library(cowplot)
})

root <- resolve_paper_root()
v <- fread(file.path(root, "data_small", "s13_visium_spots_spatial_ssgsea.tsv.gz"))
v[, cnbp_cd68 := sqrt(pmax(expr_CNBP, 0) * pmax(expr_CD68, 0))]
stopifnot(all(c("ssgsea_T_CELL_DIFF", "ssgsea_MHC_CLASS_II_REACTOME") %in% colnames(v)))

make_he_plot <- function(slide_id) {
  img_path <- file.path(root, "data_raw", "spatial", "GSE228972", paste0(slide_id, "_tissue_hires_image.png"))
  if (file.exists(img_path)) {
    im_raw <- png::readPNG(img_path)
    # Exact isomorphic H&E transform matching spot coords (x = -spatial_y = -row, y = -spatial_x = -col):
    # transpose (row->col, col->row), then reverse columns so large row (small -spatial_y) sits on LEFT
    im <- aperm(im_raw, c(2, 1, 3))
    im <- im[, dim(im)[2]:1, , drop = FALSE]
    ch <- dim(im)[1]; cw <- dim(im)[2]
    asp <- cw / ch
    if (asp >= 1) {
      x0 <- 0; x1 <- 1; hh <- 0.5 / asp; y0 <- 0.5 - hh; y1 <- 0.5 + hh
    } else {
      y0 <- 0; y1 <- 1; hw <- 0.5 * asp; x0 <- 0.5 - hw; x1 <- 0.5 + hw
    }
    ggplot() +
      annotation_raster(im, xmin = x0, xmax = x1, ymin = y0, ymax = y1, interpolate = TRUE) +
      coord_fixed(ratio = 1, xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
      labs(title = "H&E image") +
      theme_void(base_family = JTM_FONT) +
      theme(
        plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.8, hjust = 0.5, colour = "#111111", margin = margin(b = 1)),
        panel.border = element_rect(fill = NA, colour = "#222222", linewidth = 0.55),
        plot.margin = margin(2, 4, 2, 4)
      )
  } else {
    ggplot() + theme_void()
  }
}

make_ssgsea_raincloud <- function(sub_dt, col_name, xlab_txt) {
  d <- sub_dt[grp %in% c("CNBP+ macrophage", "Other myeloid"), .(grp, val = get(col_name))]
  d <- d[is.finite(val)]
  d[, grp := factor(as.character(grp), levels = c("CNBP+ macrophage", "Other myeloid"))]
  wp <- suppressWarnings(wilcox.test(val ~ grp, data = d)$p.value)
  p_lbl <- fmt_p_expr(wp)

  xr <- quantile(d$val, c(0.005, 0.995), na.rm = TRUE)
  xspan <- max(diff(xr), 1e-4)
  x_hi  <- xr[2] + 0.08 * xspan
  x_lo  <- xr[1] - 0.04 * xspan
  x_p   <- xr[1] + 0.72 * xspan

  pal_rc <- c("CNBP+ macrophage" = "#F4CA64", "Other myeloid" = "#73A9CE")

  ggplot(d, aes(x = 1, y = val)) +
    gghalves::geom_half_violin(
      data = d[grp == "Other myeloid"], aes(fill = grp), side = "r",
      colour = "#2A5878", linewidth = 0.30, alpha = 0.78, trim = TRUE, scale = "width", width = 0.42
    ) +
    gghalves::geom_half_violin(
      data = d[grp == "CNBP+ macrophage"], aes(fill = grp), side = "l",
      colour = "#8F6A16", linewidth = 0.30, alpha = 0.80, trim = TRUE, scale = "width", width = 0.42
    ) +
    geom_boxplot(
      data = d[grp == "Other myeloid"], aes(x = 1.07, y = val),
      width = 0.10, outlier.shape = NA, fill = "white", colour = "#111111", linewidth = 0.35
    ) +
    geom_boxplot(
      data = d[grp == "CNBP+ macrophage"], aes(x = 0.93, y = val),
      width = 0.10, outlier.shape = NA, fill = "white", colour = "#111111", linewidth = 0.35
    ) +
    annotate("text", x = 1.52, y = x_p, label = p_lbl, parse = TRUE,
             family = JTM_FONT, size = 2.55, colour = "#111111") +
    scale_fill_manual(values = pal_rc, guide = "none") +
    scale_x_continuous(limits = c(0.52, 1.72), expand = c(0, 0)) +
    scale_y_continuous(limits = c(x_lo, x_hi), breaks = pretty_breaks(n = 4)) +
    coord_flip() +
    labs(x = NULL, y = xlab_txt) +
    theme_jtm_box(base_size = 8.0) +
    theme(
      axis.text.y = element_blank(),
      axis.ticks.y = element_blank(),
      axis.title.x = element_text(size = 7.6, face = "bold", margin = margin(t = 1)),
      axis.text.x  = element_text(size = 7.2, face = "bold"),
      plot.margin = margin(2, 6, 3, 6)
    )
}

build_slide_card <- function(slide_id) {
  sub <- copy(v[sample == slide_id])
  # Author Cell2location.r:268-316 parent-set threshold rule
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
  half_h <- max(diff(yr) * 0.54, (diff(xr) * 0.54) / 1.30)
  half_w <- half_h * 1.30

  p_c2l <- ggplot(sub, aes(x = x_plot, y = y_plot, colour = grp)) +
    geom_point(size = 0.85, alpha = 0.92) +
    scale_colour_manual(values = PAL_VISIUM_GROUP, labels = lbl_c2l, name = NULL) +
    guides(colour = guide_legend(override.aes = list(size = 2.6, shape = 15))) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h * 1.28), expand = FALSE) +
    theme_void(base_family = JTM_FONT) +
    theme(
      legend.position = c(0.20, 0.94),
      legend.key.height = unit(2.6, "mm"),
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.4, colour = "#111111"),
      legend.background = element_rect(fill = scales::alpha("white", 0.78), colour = NA),
      plot.margin = margin(2, 2, 2, 4)
    )

  p_he <- make_he_plot(slide_id)

  cap_c <- quantile(sub$cnbp_cd68, 0.99, na.rm = TRUE)
  if (!is.finite(cap_c) || cap_c <= 0) cap_c <- 1
  p_co <- ggplot(sub[order(cnbp_cd68)], aes(x = x_plot, y = y_plot, colour = pmin(cnbp_cd68, cap_c))) +
    geom_point(size = 0.56, alpha = 0.95) +
    scale_colour_gradientn(
      colours = c("#F9F4D6", "#B7DDA8", "#5CA972", "#354A69"),
      limits = c(0, cap_c),
      breaks = c(0, cap_c),
      labels = c("min", "max"),
      name = NULL,
      guide = guide_colorbar(
        barwidth = unit(2.2, "mm"),
        barheight = unit(13, "mm"),
        label.position = "left",
        ticks = FALSE,
        frame.colour = "#333333",
        frame.linewidth = 0.35
      )
    ) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h), expand = FALSE) +
    labs(title = "CNBP_CD68") +
    theme_void(base_family = JTM_FONT) +
    theme(
      plot.title = element_text(family = JTM_FONT, face = "bold", size = 8.6, hjust = 0.58, colour = "#111111", margin = margin(b = 1)),
      panel.border = element_rect(fill = NA, colour = "#222222", linewidth = 0.55),
      legend.position = "left",
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.4, colour = "#111111"),
      legend.margin = margin(0, 1, 0, 2),
      plot.margin = margin(2, 4, 2, 2)
    )

  # REAL full-genome spatial ssGSEA raincloud panels (ZERO gap boxes!)
  p_rc1 <- make_ssgsea_raincloud(sub, "ssgsea_T_CELL_DIFF", "T cell differentiation involved in immune response")
  p_rc2 <- make_ssgsea_raincloud(sub, "ssgsea_MHC_CLASS_II_REACTOME", "MHC class II molecules")

  p_hdr <- ggplot() +
    annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "#358646", colour = NA) +
    annotate("text", x = 0.5, y = 0.5, label = slide_id, colour = "white",
             family = JTM_FONT, fontface = "bold", size = 3.8) +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void() +
    theme(plot.margin = margin(0, 0, 2, 0))

  mid_row <- (p_c2l | p_he | p_co) + plot_layout(widths = c(0.42, 0.28, 0.30))
  bot_row <- (p_rc1 | p_rc2) + plot_layout(widths = c(1, 1))
  card_inner <- (p_hdr / mid_row / bot_row) + plot_layout(heights = c(0.085, 0.615, 0.300))

  cowplot::ggdraw(card_inner) +
    theme(
      panel.border = element_rect(fill = NA, colour = "#2E7D41", linewidth = 1.15),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(3, 4, 3, 14)
    )
}

c1 <- build_slide_card("GSM7146857")
c2 <- build_slide_card("GSM7146858")

p_all <- (c1 / c2) + plot_layout(heights = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig04", "A", width_in = 9.30, height_in = 6.75)
