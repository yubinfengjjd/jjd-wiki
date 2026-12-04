#!/usr/bin/env Rscript
# SFig 13A: Compact 1x2 Visium spatial T/NK abundance strip for public PsA slides (GSM7146857 & GSM7146858)
# Directly binds frozen data_small/s13_visium_spots_c2l.tsv.gz (verified horizontal x=-spatial_y, y=-spatial_x).
# Honestly labels c2l_Other_TNK as "Other T/NK" (containing IL7R+ T) & c2l_RGS10_pos_T as "RGS10+ T".
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
v <- fread(file.path(root, "data_small", "s13_visium_spots_c2l.tsv.gz"))

ramp_s13 <- c("#EAF0D5", "#F5DBA0", "#DF7B52", "#9E1B32")

make_c2l_map <- function(sub_dt, col_name, cbar_title) {
  d <- copy(sub_dt[is.finite(get(col_name))])
  setorderv(d, col_name)
  cap <- quantile(d[[col_name]], 0.995, na.rm = TRUE)
  if (!is.finite(cap) || cap <= 0) cap <- max(d[[col_name]], na.rm = TRUE) + 0.1
  d[, val := pmin(pmax(get(col_name), 0), cap)]
  d[, `:=`(x_plot = -spatial_y, y_plot = -spatial_x)]
  xr <- range(d$x_plot, na.rm = TRUE); yr <- range(d$y_plot, na.rm = TRUE)
  xc <- mean(xr); yc <- mean(yr)
  half_h <- max(diff(yr) * 0.54, (diff(xr) * 0.54) / 1.32)
  half_w <- half_h * 1.32

  ggplot(d, aes(x = x_plot, y = y_plot, colour = val)) +
    geom_point(size = 0.80, alpha = 0.95) +
    scale_colour_gradientn(
      colours = ramp_s13,
      limits = c(0, cap),
      breaks = pretty_breaks(n = 4),
      name = cbar_title,
      guide = guide_colorbar(
        barwidth = unit(2.4, "mm"),
        barheight = unit(18, "mm"),
        title.position = "top",
        title.hjust = 0,
        ticks.colour = "#111111",
        frame.colour = "#333333",
        frame.linewidth = 0.30
      )
    ) +
    coord_fixed(ratio = 1, xlim = c(xc - half_w, xc + half_w), ylim = c(yc - half_h, yc + half_h), expand = FALSE) +
    theme_void(base_family = JTM_FONT) +
    theme(
      legend.position = "right",
      legend.title = element_text(family = JTM_FONT, face = "bold", size = 8.4, colour = "#111111"),
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.4, colour = "#111111"),
      legend.margin = margin(0, 4, 0, 1),
      plot.margin = margin(2, 2, 2, 2)
    )
}

build_slide_pair <- function(slide_id) {
  sub <- v[sample == slide_id]
  p_hdr <- ggplot() +
    annotate("text", x = 0.5, y = 0.65, label = slide_id, family = JTM_FONT, fontface = "bold", size = 3.4, colour = "#111111") +
    annotate("segment", x = 0.04, xend = 0.96, y = 0.12, yend = 0.12, colour = "#111111", linewidth = 0.60) +
    coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    theme_void() +
    theme(plot.margin = margin(0, 4, 2, 4))

  p1 <- make_c2l_map(sub, "c2l_Other_TNK", "Other T/NK")
  p2 <- make_c2l_map(sub, "c2l_RGS10_pos_T", expression(bold("RGS10"^"+" * " T")))
  (p_hdr / (p1 | p2)) + plot_layout(heights = c(0.11, 0.89))
}

p_all <- (build_slide_pair("GSM7146857") | build_slide_pair("GSM7146858")) +
  plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig13", "A", width_in = 12.28, height_in = 3.35)
