#!/usr/bin/env Rscript
# Fig 2H: Raincloud split-half violin + narrow inner boxplot of Senescence AUCell score across 12 PB myeloid subclusters
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(gghalves))

root <- resolve_paper_root()
au <- readRDS(file.path(root, "data_small", "aucell_scores_thin.rds"))
df <- data.frame(
  subcluster = factor(as.character(au$PB_Myeloid$subcluster), levels = PB_MYE_LEVELS),
  score = as.numeric(au$PB_Myeloid$REACTOME_CELLULAR_SENESCENCE)
)
rm(au); invisible(gc(FALSE))
df <- df[is.finite(df$score), ]

kw <- kruskal.test(score ~ subcluster, data = df)
y_hi <- quantile(df$score, 0.995) * 1.10

p <- ggplot(df, aes(x = subcluster, y = score, fill = subcluster)) +
  gghalves::geom_half_violin(side = "r", width = 0.85, alpha = 0.72, colour = "#222222", linewidth = 0.35, trim = TRUE) +
  geom_boxplot(width = 0.24, position = position_nudge(x = -0.14),
               fill = "white", colour = "#222222", outlier.shape = NA, linewidth = 0.42) +
  annotate("text", x = 6.5, y = y_hi * 0.96, label = fmt_p_expr(kw$p.value), parse = TRUE,
           family = JTM_FONT, size = 3.0, colour = "#111111") +
  scale_fill_manual(values = PAL_PB_MYE, guide = "none") +
  scale_y_continuous(limits = c(0, y_hi), breaks = pretty_breaks(n = 4)) +
  labs(x = NULL, y = "Senescence") +
  theme_jtm_open(base_size = 9.5) +
  theme(
    axis.text.x = element_blank(),
    axis.ticks.x = element_line(colour = "#111111", linewidth = 0.45),
    plot.margin = margin(6, 6, 2, 12)
  )

save_panel_pdf_png(p, "fig02", "H", width_in = 3.65, height_in = 2.00)
