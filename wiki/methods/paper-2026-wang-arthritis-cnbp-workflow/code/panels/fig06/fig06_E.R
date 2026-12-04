#!/usr/bin/env Rscript
# Fig 6E: GSE46750 (n=24) Normal/reactive vs Inflammatory CNBP+ macrophage bulk ssGSEA split half-violin + boxplot
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
})

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))[dataset == "GSE46750"]
wx <- fread(file.path(root, "data_small", "s12_group_wilcox.tsv"))[dataset == "GSE46750" & signature == "Syn_CNBP_mac"]
bk[, grp := factor(ifelse(group == "Normal_Reactive", "Normal/reactive", "Inflammatory"),
                   levels = c("Normal/reactive", "Inflammatory"))]
pval <- wx$p_value[1]

yr <- range(bk$Syn_CNBP_mac, na.rm = TRUE)
d_nr <- density(bk[grp == "Normal/reactive"]$Syn_CNBP_mac)
d_in <- density(bk[grp == "Inflammatory"]$Syn_CNBP_mac)
y_kde_min <- min(d_nr$x, d_in$x, yr[1])
y_kde_max <- max(d_nr$x, d_in$x, yr[2])
y_kspan <- max(y_kde_max - y_kde_min, 0.05)
pal_e <- c("Normal/reactive" = "#D8C2DC", "Inflammatory" = "#A56CA8")

p <- ggplot(bk, aes(x = 1, y = Syn_CNBP_mac)) +
  gghalves::geom_half_violin(data = bk[grp == "Normal/reactive"], aes(fill = grp), side = "l",
                             colour = NA, alpha = 0.85, trim = FALSE, width = 0.72) +
  gghalves::geom_half_violin(data = bk[grp == "Inflammatory"], aes(fill = grp), side = "r",
                             colour = NA, alpha = 0.85, trim = FALSE, width = 0.72) +
  geom_boxplot(data = bk[grp == "Normal/reactive"], aes(x = 0.90, y = Syn_CNBP_mac),
               width = 0.14, outlier.shape = NA, fill = "#ECE2EE", colour = "#222222", linewidth = 0.42) +
  geom_boxplot(data = bk[grp == "Inflammatory"], aes(x = 1.10, y = Syn_CNBP_mac),
               width = 0.14, outlier.shape = NA, fill = "#A56CA8", colour = "#222222", linewidth = 0.42) +
  annotate("text", x = 1.0, y = y_kde_max + 0.07 * y_kspan, label = fmt_p_expr(pval), parse = TRUE,
           family = JTM_FONT, size = 2.85, colour = "#111111") +
  scale_fill_manual(values = pal_e, name = NULL) +
  guides(fill = guide_legend(nrow = 2, override.aes = list(alpha = 0.9))) +
  scale_x_continuous(limits = c(0.45, 1.55)) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(y_kde_min - 0.03 * y_kspan, y_kde_max + 0.18 * y_kspan)) +
  labs(title = "GSE46750", x = NULL, y = expression(bold("CNBP"^"+"*" macrophage"))) +
  theme_jtm_open(base_size = 8.6) +
  theme(
    plot.title = element_text(size = 9.2, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    legend.position = "bottom",
    legend.key.size = unit(2.8, "mm"),
    legend.text = element_text(size = 6.8, face = "bold"),
    legend.margin = margin(0, 0, 0, 0),
    plot.margin = margin(8, 3, 2, 8)
  )

save_panel_pdf_png(p, "fig06", "E", width_in = 1.78, height_in = 2.55)
