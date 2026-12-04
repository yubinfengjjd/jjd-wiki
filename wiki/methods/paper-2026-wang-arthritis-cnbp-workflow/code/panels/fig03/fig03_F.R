#!/usr/bin/env Rscript
# Fig 3F (Plan A Full Backfill): Real GOBP_T_CELL_DIFFERENTIATION_INVOLVED_IN_IMMUNE_RESPONSE AUCell across 8 SynMye subclusters!
# Directly binds data_small/s8_syn_mye_gobp_backfill.tsv.gz (42,634 cells; donor_paired_wilcox_p = 0.03954, cell P < 1e-300).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s8_syn_mye_gobp_backfill.tsv.gz"),
            select = c("subcluster", "GOBP_T_CELL_DIFF"))
dt <- dt[subcluster %in% SYN_MYE_LEVELS & is.finite(GOBP_T_CELL_DIFF)]
dt[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]

kw_p <- kruskal.test(GOBP_T_CELL_DIFF ~ subcluster, data = dt)$p.value
p_lbl <- fmt_p_expr(kw_p)
cnbp_med <- median(dt[subcluster == "SynMye_4", GOBP_T_CELL_DIFF], na.rm = TRUE)

# Stratified jitter cloud for clean visual density matching Original Fig 3F (boxplots computed on ALL 42,634 cells!)
set.seed(42)
dt_jit <- dt[, .SD[sample(.N, min(.N, 650L))], by = subcluster]

q_hi <- quantile(dt$GOBP_T_CELL_DIFF, 0.996, na.rm = TRUE)
q_lo <- max(0, quantile(dt$GOBP_T_CELL_DIFF, 0.002, na.rm = TRUE))
lbl_x <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(dt, aes(x = subcluster, y = GOBP_T_CELL_DIFF)) +
  geom_jitter(data = dt_jit, aes(colour = subcluster), width = 0.30, size = 0.42, alpha = 0.28, show.legend = FALSE) +
  geom_hline(yintercept = cnbp_med, linetype = "dotted", colour = "#556B8D", linewidth = 0.50) +
  geom_boxplot(width = 0.44, outlier.shape = NA, fill = alpha("white", 0.72), colour = "#222222", linewidth = 0.46) +
  annotate("text", x = 4.5, y = q_hi * 1.14, label = p_lbl, parse = TRUE,
           family = JTM_FONT, size = 3.2, colour = "#111111") +
  scale_colour_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_x_discrete(labels = lbl_x) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(q_lo, q_hi * 1.21)) +
  labs(x = NULL, y = "T cell differentiation involved\nin immune response") +
  theme_jtm_box(base_size = 9.0) +
  theme(
    axis.title.y = element_text(size = 8.8, face = "bold", lineheight = 0.92),
    axis.text.x = element_text(size = 7.6, face = "bold", angle = 45, hjust = 1, vjust = 1),
    axis.text.y = element_text(size = 8.2, face = "bold"),
    plot.margin = margin(8, 8, 4, 10)
  )

save_panel_pdf_png(p, "fig03", "F", width_in = 4.20, height_in = 3.55)
