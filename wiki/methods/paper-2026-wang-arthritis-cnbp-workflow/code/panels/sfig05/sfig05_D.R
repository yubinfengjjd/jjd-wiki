#!/usr/bin/env Rscript
# SFig 5D: PB myeloid Aging atlas (REACTOME_CELLULAR_SENESCENCE) AUCell half-violin+box sorted descending by median + KW P
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
})

root <- resolve_paper_root()
au <- as.data.table(readRDS(file.path(root, "data_small", "aucell_scores_thin.rds"))$PB_Myeloid)
dt <- au[subcluster %in% PB_MYE_LEVELS & is.finite(REACTOME_CELLULAR_SENESCENCE),
         .(subcluster, val = REACTOME_CELLULAR_SENESCENCE)]
ord <- dt[, .(med = median(val)), by = subcluster][order(-med)]$subcluster
dt[, subcluster := factor(subcluster, levels = ord)]

kw_p <- kruskal.test(val ~ subcluster, data = dt)$p.value
yr <- quantile(dt$val, c(0.002, 0.998), na.rm = TRUE)
yspan <- max(diff(yr), 0.02)
lbl_x <- make_sup_expr_vec(PB_MYE_SHORT[ord], bold_face = TRUE)

p <- ggplot(dt, aes(x = subcluster, y = val, fill = subcluster)) +
  gghalves::geom_half_violin(side = "r", colour = "#333333", linewidth = 0.28, alpha = 0.78, trim = TRUE, width = 0.72) +
  geom_boxplot(width = 0.24, outlier.shape = NA, colour = "#222222", linewidth = 0.34, position = position_nudge(x = -0.14)) +
  annotate("text", x = 6.5, y = yr[2] + 0.08 * yspan, label = fmt_p_expr(kw_p), parse = TRUE, family = JTM_FONT, size = 2.60) +
  scale_fill_manual(values = PAL_PB_MYE, guide = "none") +
  scale_x_discrete(labels = lbl_x) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(yr[1] - 0.04 * yspan, yr[2] + 0.18 * yspan)) +
  labs(title = "PB myeloid", x = NULL, y = "Cellular senescence") +
  theme_jtm_box(base_size = 8.0) +
  theme(
    plot.title = element_text(size = 8.4, face = "bold", hjust = 0, margin = margin(b = 1)),
    axis.text.x = element_text(size = 6.2, face = "bold", angle = 42, hjust = 1),
    axis.text.y = element_text(size = 7.2, face = "bold"),
    axis.title.y = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(8, 6, 4, 8)
  )

save_panel_pdf_png(p, "sfig05", "D", width_in = 3.95, height_in = 2.85)
