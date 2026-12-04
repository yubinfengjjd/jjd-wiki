#!/usr/bin/env Rscript
# Fig 2E: Horizontal mirror split-half violin + nested white boxplot of Sphingolipid metabolism (GA high vs GA low)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(gghalves))

root <- resolve_paper_root()
au <- readRDS(file.path(root, "data_small", "aucell_scores_thin.rds"))
df <- data.frame(
  subcluster = as.character(au$PB_Myeloid$subcluster),
  score = as.numeric(au$PB_Myeloid$REACTOME_SPHINGOLIPID_METABOLISM),
  stringsAsFactors = FALSE
)
rm(au); invisible(gc(FALSE))

# GA-enriched PB myeloid subclusters in frozen Ro/e table: PBMye_3 (Ro/e=4.69) and PBMye_4 (CXCR2+, Ro/e=4.20)
df$grp <- factor(ifelse(df$subcluster %in% c("PBMye_3", "PBMye_4"), "GA high", "GA low"),
                 levels = c("GA high", "GA low"))
wt <- wilcox.test(df$score[df$grp == "GA high"], df$score[df$grp == "GA low"])

# Subsample smoothly only if huge (>60k OK for density)
pal_e <- c("GA high" = "#E5A5B2", "GA low" = "#9ABBD9")

p <- ggplot(df, aes(x = 1, y = score, fill = grp)) +
  gghalves::geom_half_violin(
    data = df[df$grp == "GA high", ], side = "r", colour = NA, alpha = 0.72, trim = TRUE, scale = "width", width = 0.85
  ) +
  gghalves::geom_half_violin(
    data = df[df$grp == "GA low", ], side = "l", colour = NA, alpha = 0.72, trim = TRUE, scale = "width", width = 0.85
  ) +
  geom_boxplot(
    data = df[df$grp == "GA high", ], aes(x = 1.11, y = score),
    width = 0.14, fill = NA, colour = "#222222", outlier.shape = NA, linewidth = 0.50
  ) +
  geom_boxplot(
    data = df[df$grp == "GA low", ], aes(x = 0.89, y = score),
    width = 0.14, fill = NA, colour = "#222222", outlier.shape = NA, linewidth = 0.50
  ) +
  annotate("text", x = 1.62, y = quantile(df$score, 0.55), label = fmt_p_expr(wt$p.value), parse = TRUE,
           family = JTM_FONT, size = 3.0, colour = "#111111", hjust = 0.5) +
  scale_fill_manual(values = pal_e, name = NULL) +
  scale_x_continuous(limits = c(0.15, 1.88), breaks = NULL) +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  coord_flip() +
  labs(title = "Sphingolipid metabolism", x = "Group", y = NULL) +
  theme_jtm_open(base_size = 9.5) +
  theme(
    plot.title = element_text(size = 9.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.y = element_blank(),
    axis.ticks.y = element_blank(),
    legend.position = c(0.80, 0.22),
    legend.key.size = unit(3.4, "mm"),
    legend.text = element_text(size = 8.5, face = "bold"),
    plot.margin = margin(6, 6, 4, 12)
  )

save_panel_pdf_png(p, "fig02", "E", width_in = 2.90, height_in = 1.98)
