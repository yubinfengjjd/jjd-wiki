#!/usr/bin/env Rscript
# Fig 5B: Raincloud half-violin + boxplot of GOBP_LACTATE_METABOLIC_PROCESS AUCell across 8 SynMye subclusters
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
            select = c("subcluster", "GOBP_LACTATE"))
dt <- dt[subcluster %in% SYN_MYE_LEVELS & is.finite(GOBP_LACTATE)]
dt[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]

kw_p <- kruskal.test(GOBP_LACTATE ~ subcluster, data = dt)$p.value
p_lbl <- fmt_p_expr(kw_p)
cnbp_med <- median(dt[subcluster == "SynMye_4", GOBP_LACTATE], na.rm = TRUE)

q_hi <- quantile(dt$GOBP_LACTATE, 0.996, na.rm = TRUE)
lbl_x <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(dt, aes(x = subcluster, y = GOBP_LACTATE, fill = subcluster)) +
  gghalves::geom_half_violin(side = "l", colour = "#333333", linewidth = 0.35, alpha = 0.72, trim = TRUE, width = 0.72) +
  geom_hline(yintercept = cnbp_med, linetype = "dashed", colour = "#555555", linewidth = 0.48) +
  geom_boxplot(width = 0.24, outlier.shape = NA, colour = "#222222", linewidth = 0.42, alpha = 0.92,
               position = position_nudge(x = 0.14)) +
  annotate("text", x = 2.6, y = q_hi * 1.12, label = p_lbl, parse = TRUE,
           family = JTM_FONT, size = 3.15, colour = "#111111") +
  scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_x_discrete(labels = lbl_x) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(0, q_hi * 1.20)) +
  labs(x = NULL, y = "Lactate metabolic process") +
  theme_jtm_open(base_size = 9.2) +
  theme(
    axis.title.y = element_text(size = 9.4, face = "bold"),
    axis.text.x = element_text(size = 7.8, face = "bold", angle = 45, hjust = 1, vjust = 1),
    axis.text.y = element_text(size = 8.4, face = "bold"),
    plot.margin = margin(8, 8, 4, 12)
  )

save_panel_pdf_png(p, "fig05", "B", width_in = 4.45, height_in = 3.55)
