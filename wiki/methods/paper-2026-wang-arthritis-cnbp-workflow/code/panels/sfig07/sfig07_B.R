#!/usr/bin/env Rscript
# SFig 7B: Synovium myeloid Glucose metabolism (HALLMARK_GLYCOLYSIS) half-violin+box sorted descending by median + KW P
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(ggrastr)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
            select = c("subcluster", "HALLMARK_GLYCOLYSIS"))
dt <- dt[subcluster %in% SYN_MYE_LEVELS & is.finite(HALLMARK_GLYCOLYSIS)]
ord <- dt[, .(med = median(HALLMARK_GLYCOLYSIS)), by = subcluster][order(-med)]$subcluster
dt[, subcluster := factor(subcluster, levels = ord)]

kw_p <- kruskal.test(HALLMARK_GLYCOLYSIS ~ subcluster, data = dt)$p.value
yr <- quantile(dt$HALLMARK_GLYCOLYSIS, c(0.002, 0.998), na.rm = TRUE)
yspan <- max(diff(yr), 0.02)

set.seed(42)
dt_jit <- dt[, .SD[sample(.N, min(.N, 350L))], by = subcluster]
lbl_x <- make_sup_expr_vec(SYN_MYE_SHORT[ord], bold_face = TRUE)

p <- ggplot(dt, aes(x = subcluster, y = HALLMARK_GLYCOLYSIS, fill = subcluster)) +
  gghalves::geom_half_violin(side = "r", colour = NA, alpha = 0.60, trim = TRUE, width = 0.72) +
  ggrastr::geom_jitter_rast(data = dt_jit, aes(colour = subcluster), width = 0.16, size = 0.30, alpha = 0.30, raster.dpi = 300, show.legend = FALSE) +
  geom_boxplot(width = 0.24, outlier.shape = NA, fill = "white", colour = "#222222", linewidth = 0.34, position = position_nudge(x = -0.10)) +
  annotate("text", x = 4.5, y = yr[2] + 0.08 * yspan, label = fmt_p_expr(kw_p), parse = TRUE, family = JTM_FONT, size = 2.65) +
  scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_x_discrete(labels = lbl_x) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(max(0, yr[1] - 0.04 * yspan), yr[2] + 0.18 * yspan)) +
  labs(x = NULL, y = "Glucose metabolism") +
  theme_jtm_box(base_size = 8.0) +
  theme(
    axis.text.x = element_text(size = 6.8, face = "bold", angle = 40, hjust = 1),
    axis.title.y = element_text(size = 8.2, face = "bold"),
    plot.margin = margin(8, 6, 4, 10)
  )

save_panel_pdf_png(p, "sfig07", "B", width_in = 4.55, height_in = 3.25)
