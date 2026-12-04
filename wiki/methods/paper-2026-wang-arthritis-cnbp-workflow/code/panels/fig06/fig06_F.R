#!/usr/bin/env Rscript
# Fig 6F: GSE82107 (n=17) Healthy vs OA CNBP+ macrophage bulk ssGSEA split half-violin + boxplot
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
})

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))[dataset == "GSE82107"]
wx <- fread(file.path(root, "data_small", "s12_group_wilcox.tsv"))[dataset == "GSE82107" & signature == "Syn_CNBP_mac"]
bk[, grp := factor(group, levels = c("Healthy", "OA"))]
pval <- wx$p_value[1]

yr <- range(bk$Syn_CNBP_mac, na.rm = TRUE)
yspan <- max(diff(yr), 0.05)
pal_f <- c("Healthy" = "#C9D5E6", "OA" = "#4D6F9B")

p <- ggplot(bk, aes(x = 1, y = Syn_CNBP_mac)) +
  gghalves::geom_half_violin(data = bk[grp == "Healthy"], aes(fill = grp), side = "l",
                             colour = NA, alpha = 0.85, trim = FALSE, width = 0.72) +
  gghalves::geom_half_violin(data = bk[grp == "OA"], aes(fill = grp), side = "r",
                             colour = NA, alpha = 0.85, trim = FALSE, width = 0.72) +
  geom_boxplot(data = bk[grp == "Healthy"], aes(x = 0.90, y = Syn_CNBP_mac),
               width = 0.14, outlier.shape = NA, fill = "#DFE7F2", colour = "#222222", linewidth = 0.42) +
  geom_boxplot(data = bk[grp == "OA"], aes(x = 1.10, y = Syn_CNBP_mac),
               width = 0.14, outlier.shape = NA, fill = "#4D6F9B", colour = "#222222", linewidth = 0.42) +
  annotate("text", x = 1.0, y = yr[2] + 0.24 * yspan, label = fmt_p_expr(pval), parse = TRUE,
           family = JTM_FONT, size = 2.85, colour = "#111111") +
  scale_fill_manual(values = pal_f, name = NULL) +
  guides(fill = guide_legend(nrow = 1, override.aes = list(alpha = 0.9))) +
  scale_x_continuous(limits = c(0.45, 1.55)) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(yr[1] - 0.18 * yspan, yr[2] + 0.36 * yspan)) +
  labs(title = "GSE82107", x = NULL, y = expression(bold("CNBP"^"+"*" macrophage"))) +
  theme_jtm_open(base_size = 8.6) +
  theme(
    plot.title = element_text(size = 9.2, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    legend.position = "bottom",
    legend.key.size = unit(3.2, "mm"),
    legend.text = element_text(size = 7.2, face = "bold"),
    legend.margin = margin(0, 0, 0, 0),
    plot.margin = margin(8, 3, 2, 8)
  )

save_panel_pdf_png(p, "fig06", "F", width_in = 1.78, height_in = 2.55)
