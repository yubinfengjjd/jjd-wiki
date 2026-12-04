#!/usr/bin/env Rscript
# Fig 7E: Top ANXA1 expression in Synovium Myeloid + Bottom CD28 expression in Synovium T/NK
# (CD86 is absent from 11,530-gene 8-cohort intersection of syn_mye_full.rds; disclosed in runs/fig07_notes.md)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
mye <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
             select = c("subcluster", "ANXA1"))
mye <- mye[subcluster %in% SYN_MYE_LEVELS & is.finite(ANXA1)]
mye[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]

tnk <- fread(file.path(root, "data_small", "s_wave2to4_syn_tnk_contract.tsv.gz"),
             select = c("subcluster", "CD28"))
tnk <- tnk[subcluster %in% SYN_TNK_LEVELS & is.finite(CD28)]
tnk[, subcluster := factor(subcluster, levels = SYN_TNK_LEVELS)]

lbl_mye <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)
lbl_tnk <- make_sup_expr_vec(SYN_TNK_SHORT[SYN_TNK_LEVELS], bold_face = TRUE)

p1 <- ggplot(mye, aes(x = subcluster, y = ANXA1, fill = subcluster)) +
  geom_violin(scale = "width", trim = TRUE, colour = "#222222", linewidth = 0.32, width = 0.78) +
  scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_x_discrete(labels = lbl_mye) +
  scale_y_continuous(breaks = pretty_breaks(n = 3), expand = expansion(mult = c(0.02, 0.08))) +
  labs(title = "ANXA1 (Myeloid)", x = NULL, y = "Expression level") +
  theme_jtm_open(base_size = 7.8) +
  theme(
    plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    axis.text.x = element_text(size = 6.2, face = "bold", angle = 40, hjust = 1),
    axis.text.y = element_text(size = 7.0, face = "bold"),
    axis.title.y = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(8, 4, 2, 6)
  )

p2 <- ggplot(tnk, aes(x = subcluster, y = CD28, fill = subcluster)) +
  geom_violin(scale = "width", trim = TRUE, colour = "#222222", linewidth = 0.32, width = 0.78) +
  scale_fill_manual(values = PAL_SYN_TNK, guide = "none") +
  scale_x_discrete(labels = lbl_tnk) +
  scale_y_continuous(breaks = pretty_breaks(n = 3), expand = expansion(mult = c(0.02, 0.08))) +
  labs(title = "CD28 (T/NK)", x = NULL, y = "Expression level") +
  theme_jtm_open(base_size = 7.8) +
  theme(
    plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    axis.text.x = element_text(size = 6.4, face = "bold", angle = 40, hjust = 1),
    axis.text.y = element_text(size = 7.0, face = "bold"),
    axis.title.y = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(2, 4, 4, 6)
  )

p_all <- (p1 / p2) + plot_layout(heights = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig07", "E", width_in = 2.85, height_in = 3.25)
