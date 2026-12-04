#!/usr/bin/env Rscript
# SFig 6H: Visium 2 public PsA slides (GSM7146857, GSM7146858) descriptive threshold-distribution diagnostic
# Honest descriptive distribution of log1p(c2l T/NK abundance) across mutually exclusive thresholded spot groups.
# Zero circular inferential testing (no P-value / no rank test): grouping and metric share T/NK threshold and GSM7146857 has n=1 in CNBP+ mac.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
v <- fread(file.path(root, "data_small", "s13_visium_spots_spatial_ssgsea.tsv.gz"))

make_slide <- function(sl, show_y, show_leg = TRUE) {
  sub <- copy(v[sample == sl])
  mye_sum <- sub$c2l_CNBP_pos_Mac + sub$c2l_Other_Myeloid
  tnk_sum <- sub$c2l_CD56pos_CD16neg_NK + sub$c2l_RGS10_pos_T + sub$c2l_Other_TNK
  mye_nod <- mye_sum > mean(mye_sum)
  tnk_nod <- tnk_sum > mean(tnk_sum)
  m_cnbp  <- mean(sub$c2l_CNBP_pos_Mac[mye_nod])
  sub[, grp := ifelse(mye_nod & c2l_CNBP_pos_Mac > m_cnbp & !tnk_nod, "CNBP+ macrophage",
               ifelse(tnk_nod & !(mye_nod & c2l_CNBP_pos_Mac > m_cnbp), "T/NK cell", NA_character_))]
  sub[, tnk_val := log1p(tnk_sum)]
  d <- sub[!is.na(grp), .(grp = factor(grp, levels = c("CNBP+ macrophage", "T/NK cell")),
                          val = tnk_val)]
  n1 <- sum(d$grp == "CNBP+ macrophage")
  n2 <- sum(d$grp == "T/NK cell")
  yr <- range(d$val, na.rm = TRUE)
  yspan <- max(diff(yr), 0.15)
  d_box <- d[, if (.N >= 3L) .SD, by = grp]

  set.seed(42)
  ggplot(d, aes(x = grp, y = val, fill = grp)) +
    geom_jitter(aes(colour = grp), width = 0.14, size = 1.25, alpha = 0.55, show.legend = FALSE) +
    { if (nrow(d_box) > 0L)
        geom_boxplot(data = d_box, width = 0.50, outlier.shape = NA, colour = "#222222",
                     linewidth = 0.42, alpha = 0.85, show.legend = show_leg) } +
    stat_summary(fun = median, geom = "crossbar", width = 0.50, linewidth = 0.45, colour = "#111111", show.legend = FALSE) +
    annotate("text", x = 1, y = yr[2] + 0.10 * yspan, label = sprintf("n = %d", n1),
             family = JTM_FONT, fontface = "bold", size = 2.55, colour = "#111111") +
    annotate("text", x = 2, y = yr[2] + 0.10 * yspan, label = sprintf("n = %d", n2),
             family = JTM_FONT, fontface = "bold", size = 2.55, colour = "#111111") +
    scale_fill_manual(values = c("CNBP+ macrophage" = "#F4CA64", "T/NK cell" = "#9AC27B"),
                      limits = c("CNBP+ macrophage", "T/NK cell"), drop = FALSE,
                      labels = c(expression(bold("CNBP"^"+"*" macrophage")), expression(bold("T/NK cell"))),
                      name = NULL, guide = if (show_leg) "legend" else "none") +
    scale_colour_manual(values = c("CNBP+ macrophage" = "#B88C24", "T/NK cell" = "#558238"),
                        limits = c("CNBP+ macrophage", "T/NK cell"), drop = FALSE, guide = "none") +
    scale_x_discrete(limits = c("CNBP+ macrophage", "T/NK cell"), drop = FALSE,
                     labels = c(expression(bold("CNBP"^"+"*" mac")), expression(bold("T/NK cell")))) +
    scale_y_continuous(breaks = pretty_breaks(n = 4)) +
    coord_cartesian(ylim = c(max(0, yr[1] - 0.08 * yspan), yr[2] + 0.22 * yspan)) +
    labs(title = sl, x = NULL, y = if (show_y) "T/NK abundance\n(log1p c2l)" else NULL) +
    theme_jtm_open(base_size = 8.2) +
    theme(
      plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_text(size = 7.6, face = "bold"),
      axis.title.y = element_text(size = 8.0, face = "bold", lineheight = 0.90),
      plot.margin = margin(8, 8, 2, 10)
    )
}

p_all <- (make_slide("GSM7146857", TRUE, FALSE) | make_slide("GSM7146858", FALSE, TRUE)) +
  plot_layout(guides = "collect") &
  theme(legend.position = "bottom", legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.0),
        plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig06", "H", width_in = 8.55, height_in = 2.80)
