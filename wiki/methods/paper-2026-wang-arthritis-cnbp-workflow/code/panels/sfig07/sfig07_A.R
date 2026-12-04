#!/usr/bin/env Rscript
# SFig 7A: Visium 2 public PsA slides (GSM7146857, GSM7146858) Acute Inflammation half-violin+box+jitter
# (SDY2213 4 RA slides excluded per Gate 1 Option B, disclosed in runs/sfig07_notes.md)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(patchwork)
})

root <- resolve_paper_root()
v <- fread(file.path(root, "data_small", "s13_visium_spots_spatial_ssgsea.tsv.gz"))

make_slide <- function(sl, show_y) {
  sub <- copy(v[sample == sl])
  mye_sum <- sub$c2l_CNBP_pos_Mac + sub$c2l_Other_Myeloid
  mye_nod <- mye_sum > mean(mye_sum)
  m_cnbp  <- mean(sub$c2l_CNBP_pos_Mac[mye_nod])
  sub[, grp := ifelse(mye_nod & c2l_CNBP_pos_Mac > m_cnbp, "CNBP+ macrophage",
               ifelse(mye_nod, "Other myeloid", NA_character_))]
  d <- sub[!is.na(grp) & is.finite(ssgsea_ACUTE_INFLAMMATION),
           .(grp = factor(grp, levels = c("CNBP+ macrophage", "Other myeloid")), val = ssgsea_ACUTE_INFLAMMATION)]
  wp <- suppressWarnings(wilcox.test(val ~ grp, data = d)$p.value)
  yr <- range(d$val, na.rm = TRUE)
  yspan <- max(diff(yr), 0.05)
  yb <- yr[2] + 0.08 * yspan
  tk <- 0.03 * yspan

  set.seed(42)
  ggplot(d, aes(x = grp, y = val, fill = grp, colour = grp)) +
    gghalves::geom_half_violin(side = "r", alpha = 0.45, colour = "#333333", linewidth = 0.32, trim = TRUE, width = 0.65,
                               position = position_nudge(x = 0.12)) +
    geom_jitter(width = 0.10, size = 0.55, alpha = 0.35, show.legend = FALSE) +
    geom_boxplot(width = 0.24, outlier.shape = NA, colour = "#222222", alpha = 0.72, linewidth = 0.40) +
    annotate("segment", x = c(1, 1, 2), xend = c(2, 1, 2), y = c(yb, yb, yb), yend = c(yb, yb - tk, yb - tk),
             colour = "#222222", linewidth = 0.38) +
    annotate("text", x = 1.5, y = yb + 0.06 * yspan, label = fmt_p_expr(wp), parse = TRUE, family = JTM_FONT, size = 2.65, colour = "#111111") +
    scale_fill_manual(values = c("CNBP+ macrophage" = "#F4CA64", "Other myeloid" = "#9AB8D8"),
                      labels = c(expression(bold("CNBP"^"+"*" macrophage")), expression(bold("Other myeloid"))), name = NULL) +
    scale_colour_manual(values = c("CNBP+ macrophage" = "#C99A2E", "Other myeloid" = "#5A84B0"), guide = "none") +
    scale_y_continuous(breaks = pretty_breaks(n = 4)) +
    coord_cartesian(ylim = c(yr[1] - 0.04 * yspan, yr[2] + 0.22 * yspan)) +
    labs(title = sl, x = NULL, y = if (show_y) "Regulation of acute\ninflammatory response" else NULL) +
    theme_jtm_box(base_size = 8.2) +
    theme(
      plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_blank(),
      axis.ticks.x = element_blank(),
      axis.title.y = element_text(size = 7.8, face = "bold", lineheight = 0.90),
      plot.margin = margin(8, 10, 4, 12)
    )
}

p_all <- (make_slide("GSM7146857", TRUE) | make_slide("GSM7146858", FALSE)) +
  plot_layout(guides = "collect") &
  theme(legend.position = "right", legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.2),
        plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig07", "A", width_in = 13.30, height_in = 2.65)
