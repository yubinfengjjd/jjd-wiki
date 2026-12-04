#!/usr/bin/env Rscript
# SFig 6I: Visium 2 public PsA slides (GSM7146857, GSM7146858) CNBP_CD68 co-expression boxplot (CNBP+ macrophage vs Other myeloid)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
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
  sub[, coex := sqrt(pmax(expr_CNBP, 0) * pmax(expr_CD68, 0))]
  d <- sub[!is.na(grp), .(grp = factor(grp, levels = c("CNBP+ macrophage", "Other myeloid")), val = coex)]
  wp <- suppressWarnings(wilcox.test(val ~ grp, data = d)$p.value)
  yr <- quantile(d$val, c(0.01, 0.99), na.rm = TRUE)
  yspan <- max(diff(yr), 0.1)

  ggplot(d, aes(x = grp, y = val, fill = grp)) +
    geom_boxplot(width = 0.54, outlier.shape = NA, colour = "#222222", linewidth = 0.42) +
    annotate("text", x = 1.5, y = yr[2] + 0.12 * yspan, label = fmt_p_expr(wp), parse = TRUE, family = JTM_FONT, size = 2.65) +
    scale_fill_manual(values = c("CNBP+ macrophage" = "#F4CA64", "Other myeloid" = "#9AB8D8"),
                      labels = c(expression(bold("CNBP"^"+"*" macrophage")), expression(bold("Other myeloid"))), name = NULL) +
    scale_y_continuous(breaks = pretty_breaks(n = 4)) +
    coord_cartesian(ylim = c(0, yr[2] + 0.25 * yspan)) +
    labs(title = sl, x = NULL, y = if (show_y) "CNBP_CD68" else NULL) +
    theme_jtm_open(base_size = 8.2) +
    theme(
      plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_blank(),
      axis.title.y = element_text(size = 8.2, face = "bold"),
      plot.margin = margin(8, 12, 4, 12)
    )
}

p_all <- (make_slide("GSM7146857", TRUE) | make_slide("GSM7146858", FALSE)) +
  plot_layout(guides = "collect") &
  theme(legend.position = "right", legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.2),
        plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig06", "I", width_in = 13.10, height_in = 2.20)
