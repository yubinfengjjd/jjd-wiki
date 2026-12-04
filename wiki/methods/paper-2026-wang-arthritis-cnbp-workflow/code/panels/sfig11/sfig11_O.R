#!/usr/bin/env Rscript
# SFig 11O: Visium RGS10+ T hotspot minimum distance boxplots (GSM7146857 & GSM7146858)
# Directly binds frozen s14_spottedpy_native_distances_raw.tsv + frozen wilcox_p in s14_spottedpy_distances.tsv (0 inline stat calls).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
raw <- fread(file.path(root, "data_small", "s14_spottedpy_native_distances_raw.tsv"))
st  <- fread(file.path(root, "data_small", "s14_spottedpy_distances.tsv"))
dist_col <- setdiff(colnames(raw), c("primary_variable", "comparison_variable", "primary_index", "batch", "hotspot_number"))[1]

pal_hc <- c("CNBP+ macrophage hotspots" = "#F4CA64", "CNBP+ macrophage coldspots" = "#9CD4C0")
lbl_hc <- make_sup_expr_vec(names(pal_hc), bold_face = TRUE)
names(lbl_hc) <- names(pal_hc)

make_box <- function(slide_id, ylab_txt = NULL, show_leg = FALSE) {
  d <- raw[batch == slide_id & comparison_variable == "c2l_RGS10_pos_T_hot" &
           primary_variable %in% c("c2l_CNBP_pos_Mac_hot", "c2l_CNBP_pos_Mac_cold"),
           .(dist = as.numeric(get(dist_col)), primary_variable)]
  d <- d[is.finite(dist)]
  d[, grp := ifelse(primary_variable == "c2l_CNBP_pos_Mac_hot", "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots")]
  d[, grp := factor(grp, levels = names(pal_hc))]

  wp <- st[slide == slide_id & target == "c2l_RGS10_pos_T_hot", wilcox_p][1]
  p_lbl <- fmt_p_expr(wp)
  ymax <- max(d[, quantile(dist, 0.99, na.rm = TRUE), by = grp]$V1)

  ggplot(d, aes(x = grp, y = dist, fill = grp)) +
    geom_boxplot(width = 0.50, outlier.shape = NA, colour = "#222222", linewidth = 0.42) +
    annotate("text", x = 1.5, y = ymax * 1.15, label = p_lbl, parse = TRUE,
             family = JTM_FONT, size = 2.85, colour = "#111111") +
    scale_fill_manual(values = pal_hc, labels = lbl_hc, name = NULL) +
    scale_y_continuous(breaks = pretty_breaks(n = 5)) +
    coord_cartesian(ylim = c(0, ymax * 1.28)) +
    labs(title = paste0(slide_id, " (RGS10\u207A T hotspots)"), x = NULL, y = ylab_txt) +
    theme_jtm_box(base_size = 8.0) +
    theme(
      plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_blank(),
      axis.ticks.x = element_blank(),
      axis.title.y = element_text(size = 8.2, face = "bold"),
      axis.text.y = element_text(size = 7.6, face = "bold"),
      legend.position = if (show_leg) "right" else "none",
      legend.key.size = unit(3.8, "mm"),
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.6),
      plot.margin = margin(4, 6, 4, 4)
    )
}

p_all <- (make_box("GSM7146857", "Distance", FALSE) | make_box("GSM7146858", "Distance", TRUE)) +
  plot_layout(widths = c(1, 1), guides = "collect") &
  theme(legend.position = "right", plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig11", "O", width_in = 6.60, height_in = 2.68)
