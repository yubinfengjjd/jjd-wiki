#!/usr/bin/env Rscript
# Fig 6A: GSE89408 (n=202) CNBP+ macrophage bulk ssGSEA across Healthy/OA/RA with exact s12_group_wilcox.tsv P brackets
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))[dataset == "GSE89408"]
wx <- fread(file.path(root, "data_small", "s12_group_wilcox.tsv"))[dataset == "GSE89408" & signature == "Syn_CNBP_mac"]

bk[, group := factor(group, levels = c("Healthy", "OA", "RA"))]
p_ho <- wx[group1 == "Healthy" & group2 == "OA", p_value][1]
p_or <- wx[group1 == "OA" & group2 == "RA", p_value][1]
p_hr <- wx[group1 == "Healthy" & group2 == "RA", p_value][1]

ymax <- max(bk$Syn_CNBP_mac, na.rm = TRUE)
ymin <- min(bk$Syn_CNBP_mac, na.rm = TRUE)
yspan <- max(ymax - ymin, 0.05)
y1 <- ymax + 0.08 * yspan
y2 <- ymax + 0.22 * yspan
y3 <- ymax + 0.36 * yspan
h_tick <- 0.03 * yspan

pal_g <- c("Healthy" = "#7F8C9B", "OA" = "#6D8EC0", "RA" = "#4B8E5B")

p <- ggplot(bk, aes(x = group, y = Syn_CNBP_mac, colour = group)) +
  geom_jitter(width = 0.20, size = 1.05, alpha = 0.65) +
  geom_boxplot(width = 0.48, outlier.shape = NA, fill = alpha("white", 0.55), linewidth = 0.52) +
  annotate("segment", x = c(1,1,2), xend = c(2,1,2), y = c(y1,y1,y1), yend = c(y1,y1-h_tick,y1-h_tick), colour = "#222222", linewidth = 0.38) +
  annotate("text", x = 1.5, y = y1 + 0.04 * yspan, label = fmt_p_expr(p_ho), parse = TRUE, family = JTM_FONT, size = 2.45) +
  annotate("segment", x = c(2,2,3), xend = c(3,2,3), y = c(y2,y2,y2), yend = c(y2,y2-h_tick,y2-h_tick), colour = "#222222", linewidth = 0.38) +
  annotate("text", x = 2.5, y = y2 + 0.04 * yspan, label = fmt_p_expr(p_or), parse = TRUE, family = JTM_FONT, size = 2.45) +
  annotate("segment", x = c(1,1,3), xend = c(3,1,3), y = c(y3,y3,y3), yend = c(y3,y3-h_tick,y3-h_tick), colour = "#222222", linewidth = 0.38) +
  annotate("text", x = 2.0, y = y3 + 0.04 * yspan, label = fmt_p_expr(p_hr), parse = TRUE, family = JTM_FONT, size = 2.45) +
  scale_colour_manual(values = pal_g, guide = "none") +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(ymin - 0.06 * yspan, ymax + 0.50 * yspan)) +
  labs(title = "GSE89408", x = NULL, y = expression(bold("CNBP"^"+"*" macrophage"))) +
  theme_jtm_open(base_size = 8.6) +
  theme(
    plot.title = element_text(size = 9.2, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 8.2, face = "bold"),
    plot.margin = margin(8, 4, 4, 10)
  )

save_panel_pdf_png(p, "fig06", "A", width_in = 1.76, height_in = 2.55)
