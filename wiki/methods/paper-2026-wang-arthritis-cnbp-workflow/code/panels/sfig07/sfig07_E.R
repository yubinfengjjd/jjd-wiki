#!/usr/bin/env Rscript
# SFig 7E: Full-model CytoTRACE2_Score across synovial monocyte subclusters (EML4+ mono, CCL4+ mono, APOBEC3A+ mono) + KW P
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(ggrastr)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s10_cytotrace2_syn_mye.tsv"),
            select = c("subcluster", "CytoTRACE2_Score"))
mono_cl <- c("SynMye_6", "SynMye_3", "SynMye_1")
dt <- dt[subcluster %in% mono_cl & is.finite(CytoTRACE2_Score)]
dt[, subcluster := factor(subcluster, levels = mono_cl)]

kw_p <- kruskal.test(CytoTRACE2_Score ~ subcluster, data = dt)$p.value
ymax <- quantile(dt$CytoTRACE2_Score, 0.998, na.rm = TRUE)
set.seed(42)
dt_jit <- dt[, .SD[sample(.N, min(.N, 500L))], by = subcluster]
lbl_x <- make_sup_expr_vec(SYN_MYE_SHORT[mono_cl], bold_face = TRUE)

p <- ggplot(dt, aes(x = subcluster, y = CytoTRACE2_Score, fill = subcluster)) +
  gghalves::geom_half_violin(side = "r", colour = NA, alpha = 0.55, trim = TRUE, width = 0.72) +
  ggrastr::geom_jitter_rast(data = dt_jit, aes(colour = subcluster), width = 0.14, size = 0.35, alpha = 0.35, raster.dpi = 300, show.legend = FALSE) +
  geom_boxplot(width = 0.24, outlier.shape = NA, fill = "white", colour = "#222222", linewidth = 0.36, position = position_nudge(x = -0.10)) +
  annotate("text", x = 2.0, y = ymax * 1.08, label = fmt_p_expr(kw_p), parse = TRUE, family = JTM_FONT, size = 2.55) +
  scale_fill_manual(values = PAL_SYN_MYE[mono_cl], guide = "none") +
  scale_colour_manual(values = PAL_SYN_MYE[mono_cl], guide = "none") +
  scale_x_discrete(labels = lbl_x) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(0, ymax * 1.18)) +
  labs(x = NULL, y = "CytoTRACE2 score") +
  theme_jtm_box(base_size = 8.0) +
  theme(
    axis.text.x = element_text(size = 7.2, face = "bold", angle = 35, hjust = 1),
    axis.title.y = element_text(size = 8.2, face = "bold"),
    plot.margin = margin(8, 6, 4, 10)
  )

save_panel_pdf_png(p, "sfig07", "E", width_in = 2.75, height_in = 3.25)
