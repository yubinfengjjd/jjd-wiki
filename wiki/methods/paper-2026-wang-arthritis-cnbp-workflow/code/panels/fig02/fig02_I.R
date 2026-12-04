#!/usr/bin/env Rscript
# Fig 2I: Borderless pastel vertical violin plot of ICAM1 expression across 12 PB Myeloid subclusters
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))

root <- resolve_paper_root()
pbm <- readRDS(file.path(root, "data_small", "pb_mye_thin.rds"))
df <- data.frame(
  subcluster = factor(as.character(pbm$meta$subcluster), levels = PB_MYE_LEVELS),
  expr = as.numeric(pbm$expr_key["ICAM1", ])
)
rm(pbm); invisible(gc(FALSE))

x_lbls <- make_sup_expr_vec(PB_MYE_SHORT[PB_MYE_LEVELS], bold_face = TRUE)
names(x_lbls) <- PB_MYE_LEVELS

p <- ggplot(df, aes(x = subcluster, y = expr, fill = subcluster)) +
  geom_violin(colour = NA, scale = "width", width = 0.85, trim = TRUE, alpha = 0.82) +
  scale_fill_manual(values = PAL_PB_MYE, guide = "none") +
  scale_x_discrete(labels = x_lbls) +
  scale_y_continuous(breaks = pretty_breaks(n = 4), expand = expansion(mult = c(0.02, 0.06))) +
  labs(title = "ICAM1", x = NULL, y = "Expression level") +
  theme_jtm_open(base_size = 9.5) +
  theme(
    plot.title = element_text(size = 10, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.6),
    plot.margin = margin(4, 6, 2, 12)
  )

save_panel_pdf_png(p, "fig02", "I", width_in = 3.65, height_in = 2.02)
