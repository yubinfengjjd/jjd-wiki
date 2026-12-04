#!/usr/bin/env Rscript
# SFig 7H: Native SpottedPy minimum distance half-violins across 2 public PsA Visium slides (GSM7146857, GSM7146858)
# Contrasts CNBP+ macrophage hotspots (gold) vs coldspots (mint) to Glycolysis-MYC hotspots (s14_spottedpy_native_distances_raw.tsv)
# and Acute Inflammation hotspots (s14_spottedpy_ssgsea_distances_raw.tsv). SDY2213 4 RA slides disclosed in runs/sfig07_notes.md.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(patchwork)
})

root <- resolve_paper_root()
raw_nat <- fread(file.path(root, "data_small", "s14_spottedpy_native_distances_raw.tsv"))
setnames(raw_nat, make.unique(names(raw_nat)))
d_gly <- raw_nat[primary_variable %in% c("c2l_CNBP_pos_Mac_hot", "c2l_CNBP_pos_Mac_cold") &
                 comparison_variable == "sig_GLYCOLYSIS_MYC_hot",
                 .(batch, grp = ifelse(primary_variable == "c2l_CNBP_pos_Mac_hot", "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"),
                   target = "Glycolysis-MYC hotspots", dist = as.numeric(min_distance))]

raw_ss <- fread(file.path(root, "data_small", "s14_spottedpy_ssgsea_distances_raw.tsv"))
setnames(raw_ss, make.unique(names(raw_ss)))
d_inf <- raw_ss[direction == "celltype_to_pathway" &
                primary_variable %in% c("c2l_CNBP_pos_Mac_hot", "c2l_CNBP_pos_Mac_cold") &
                comparison_variable == "ssgsea_ACUTE_INFLAMMATION_hot",
                .(batch, grp = ifelse(primary_variable == "c2l_CNBP_pos_Mac_hot", "CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"),
                  target = "Acute inflammation hotspots", dist = as.numeric(min_distance))]

dt <- rbind(d_gly, d_inf)[is.finite(dist)]
dt[, grp := factor(grp, levels = c("CNBP+ macrophage hotspots", "CNBP+ macrophage coldspots"))]
dt[, target := factor(target, levels = c("Glycolysis-MYC hotspots", "Acute inflammation hotspots"))]

pal_hc <- c("CNBP+ macrophage hotspots" = "#F2CA65", "CNBP+ macrophage coldspots" = "#80C7B5")
lbl_hc <- c(expression(bold("CNBP"^"+"*" macrophage hotspots")), expression(bold("CNBP"^"+"*" macrophage coldspots")))

make_slide <- function(sl, show_y) {
  sub <- dt[batch == sl]
  stats <- sub[, .(med = median(dist), q25 = quantile(dist, 0.25), q75 = quantile(dist, 0.75)), by = .(target, grp)]
  pvals <- sub[, .(pval = suppressWarnings(wilcox.test(dist ~ grp)$p.value), y_hi = max(dist, na.rm = TRUE)), by = target]
  pvals[, p_lbl := vapply(pval, fmt_p_expr, character(1))]
  ymax <- max(sub$dist, na.rm = TRUE)

  ggplot(sub, aes(x = target, y = dist, fill = grp)) +
    gghalves::geom_half_violin(data = sub[grp == "CNBP+ macrophage hotspots"], side = "l",
                               colour = NA, alpha = 0.85, trim = TRUE, scale = "width", width = 0.62) +
    gghalves::geom_half_violin(data = sub[grp == "CNBP+ macrophage coldspots"], side = "r",
                               colour = NA, alpha = 0.85, trim = TRUE, scale = "width", width = 0.62) +
    geom_linerange(data = stats[grp == "CNBP+ macrophage hotspots"],
                   aes(x = as.numeric(target) - 0.08, ymin = q25, ymax = q75), inherit.aes = FALSE, colour = "#111111", linewidth = 0.55) +
    geom_point(data = stats[grp == "CNBP+ macrophage hotspots"],
               aes(x = as.numeric(target) - 0.08, y = med), inherit.aes = FALSE, colour = "#111111", size = 1.6) +
    geom_linerange(data = stats[grp == "CNBP+ macrophage coldspots"],
                   aes(x = as.numeric(target) + 0.08, ymin = q25, ymax = q75), inherit.aes = FALSE, colour = "#111111", linewidth = 0.55) +
    geom_point(data = stats[grp == "CNBP+ macrophage coldspots"],
               aes(x = as.numeric(target) + 0.08, y = med), inherit.aes = FALSE, colour = "#111111", size = 1.6) +
    geom_text(data = pvals, aes(x = target, y = ymax * 1.08, label = p_lbl),
              inherit.aes = FALSE, parse = TRUE, family = JTM_FONT, size = 2.65, colour = "#111111") +
    scale_fill_manual(values = pal_hc, labels = lbl_hc, name = NULL) +
    scale_y_continuous(limits = c(0, ymax * 1.18), breaks = pretty_breaks(n = 4)) +
    labs(title = sl, x = NULL, y = if (show_y) "distance" else NULL) +
    theme_jtm_open(base_size = 8.2) +
    theme(
      plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_text(size = 7.4, face = "bold", angle = 22, hjust = 1),
      axis.title.y = element_text(size = 8.2, face = "bold"),
      plot.margin = margin(8, 10, 4, 10)
    )
}

p_all <- (make_slide("GSM7146857", TRUE) | make_slide("GSM7146858", FALSE)) +
  plot_layout(guides = "collect") &
  theme(legend.position = "bottom", legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.0),
        plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig07", "H", width_in = 9.30, height_in = 4.15)
