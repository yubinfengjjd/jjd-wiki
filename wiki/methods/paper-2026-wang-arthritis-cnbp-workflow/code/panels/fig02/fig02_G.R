#!/usr/bin/env Rscript
# Fig 2G: Native ggridges density ridge plot of full-model CytoTRACE2 scores across 12 PB Myeloid subclusters
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggridges)
})

root <- resolve_paper_root()
ct <- fread(file.path(root, "data_small", "s10_cytotrace2_pb_mye.tsv"))
ct <- ct[is.finite(CytoTRACE2_Score)]
ct[, subcluster := factor(as.character(subcluster), levels = PB_MYE_LEVELS)]

kw <- kruskal.test(CytoTRACE2_Score ~ subcluster, data = ct)
y_lbls <- make_sup_expr_vec(PB_MYE_SHORT[PB_MYE_LEVELS], bold_face = TRUE)
names(y_lbls) <- PB_MYE_LEVELS

p <- ggplot(ct, aes(x = CytoTRACE2_Score, y = subcluster, fill = subcluster)) +
  ggridges::geom_density_ridges(
    scale = 1.35, rel_min_height = 0.01, alpha = 0.68,
    colour = "#222222", linewidth = 0.42
  ) +
  annotate("text", x = 0.50, y = 12.95, label = fmt_p_expr(kw$p.value), parse = TRUE,
           family = JTM_FONT, size = 3.1, colour = "#111111") +
  scale_fill_manual(values = PAL_PB_MYE, guide = "none") +
  scale_y_discrete(labels = y_lbls, expand = expansion(add = c(0.3, 1.35))) +
  scale_x_continuous(limits = c(-0.08, 1.08), breaks = c(0.0, 0.4, 0.8), expand = c(0, 0)) +
  labs(x = "CytoTRACE2", y = NULL) +
  theme_jtm_open(base_size = 9.5) +
  theme(
    axis.text.y = element_text(size = 8.4, face = "bold"),
    axis.text.x = element_text(size = 8.8, face = "bold"),
    plot.margin = margin(8, 8, 4, 8)
  )

save_panel_pdf_png(p, "fig02", "G", width_in = 3.85, height_in = 4.07)
