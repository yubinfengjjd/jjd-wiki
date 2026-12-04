#!/usr/bin/env Rscript
# SFig 6F: Synovium myeloid GOBP_ACUTE_INFLAMM AUCell violin+jitter+box + mean trend line + KW P
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrastr)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s8_syn_mye_gobp_backfill.tsv.gz"),
            select = c("subcluster", "GOBP_ACUTE_INFLAMM"))
dt <- dt[subcluster %in% SYN_MYE_LEVELS & is.finite(GOBP_ACUTE_INFLAMM)]
dt[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]

kw_p <- kruskal.test(GOBP_ACUTE_INFLAMM ~ subcluster, data = dt)$p.value
m_dt <- dt[, .(m = mean(GOBP_ACUTE_INFLAMM)), by = subcluster]
m_all <- mean(dt$GOBP_ACUTE_INFLAMM, na.rm = TRUE)
ymax <- quantile(dt$GOBP_ACUTE_INFLAMM, 0.998, na.rm = TRUE)

set.seed(42)
dt_jit <- dt[, .SD[sample(.N, min(.N, 450L))], by = subcluster]
lbl_x <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(dt, aes(x = subcluster, y = GOBP_ACUTE_INFLAMM, fill = subcluster)) +
  geom_violin(scale = "width", trim = TRUE, colour = NA, alpha = 0.45, width = 0.80) +
  ggrastr::geom_jitter_rast(data = dt_jit, aes(colour = subcluster), width = 0.22, size = 0.35, alpha = 0.35, raster.dpi = 300, show.legend = FALSE) +
  geom_hline(yintercept = m_all, linetype = "dotted", colour = "#4B74A8", linewidth = 0.55) +
  geom_boxplot(width = 0.24, outlier.shape = NA, fill = "white", colour = "#222222", linewidth = 0.35) +
  geom_line(data = m_dt, aes(x = as.numeric(subcluster), y = m, group = 1), inherit.aes = FALSE,
            linetype = "dashed", colour = "#444444", linewidth = 0.55) +
  annotate("text", x = 4.5, y = ymax * 1.07, label = fmt_p_expr(kw_p), parse = TRUE, family = JTM_FONT, size = 2.65) +
  scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_x_discrete(labels = lbl_x) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(0, ymax * 1.15)) +
  labs(x = NULL, y = "Regulation of acute inflammatory\nresponse") +
  theme_jtm_box(base_size = 8.0) +
  theme(
    axis.text.x = element_text(size = 6.8, face = "bold", angle = 40, hjust = 1),
    axis.title.y = element_text(size = 7.6, face = "bold", lineheight = 0.90),
    plot.margin = margin(8, 6, 4, 8)
  )

save_panel_pdf_png(p, "sfig06", "F", width_in = 4.50, height_in = 3.45)
