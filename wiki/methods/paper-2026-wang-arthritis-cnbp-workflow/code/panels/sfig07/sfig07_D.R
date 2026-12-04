#!/usr/bin/env Rscript
# SFig 7D: Synovium myeloid LDHA expression boxplot across 8 subclusters + KW P
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s_wave2to4_syn_mye_contract.tsv.gz"),
            select = c("subcluster", "LDHA"))
dt <- dt[subcluster %in% SYN_MYE_LEVELS & is.finite(LDHA)]
dt[, subcluster := factor(subcluster, levels = SYN_MYE_LEVELS)]

kw_p <- kruskal.test(LDHA ~ subcluster, data = dt)$p.value
ymax <- quantile(dt$LDHA, 0.995, na.rm = TRUE)
lbl_x <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)

p <- ggplot(dt, aes(x = subcluster, y = LDHA, fill = subcluster)) +
  geom_boxplot(width = 0.56, outlier.shape = NA, colour = "#222222", linewidth = 0.38) +
  annotate("text", x = 2.0, y = ymax * 1.16, label = fmt_p_expr(kw_p), parse = TRUE, family = JTM_FONT, size = 2.65) +
  scale_fill_manual(values = PAL_SYN_MYE, guide = "none") +
  scale_x_discrete(labels = lbl_x) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_cartesian(ylim = c(0, ymax * 1.25)) +
  labs(x = NULL, y = "LDHA") +
  theme_jtm_box(base_size = 8.0) +
  theme(
    axis.text.x = element_text(size = 6.8, face = "bold", angle = 40, hjust = 1),
    axis.title.y = element_text(size = 8.4, face = "bold"),
    plot.margin = margin(8, 8, 4, 10)
  )

save_panel_pdf_png(p, "sfig07", "D", width_in = 4.30, height_in = 3.25)
