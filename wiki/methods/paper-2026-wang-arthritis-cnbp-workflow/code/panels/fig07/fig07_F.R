#!/usr/bin/env Rscript
# Fig 7F: Stacked RGS10 & IL7R violins+boxplots across Synovium T/NK subclusters + Kruskal-Wallis P
# (IFN AUCell for TNK absent from frozen aucell_scores_thin.rds; transparently disclosed in runs/fig07_notes.md)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
tnk <- fread(file.path(root, "data_small", "s_wave2to4_syn_tnk_contract.tsv.gz"),
             select = c("subcluster", "RGS10", "IL7R"))
tnk <- tnk[subcluster %in% SYN_TNK_LEVELS]
tnk[, subcluster := factor(subcluster, levels = SYN_TNK_LEVELS)]
lbl_tnk <- make_sup_expr_vec(SYN_TNK_SHORT[SYN_TNK_LEVELS], bold_face = TRUE)

make_vln <- function(col_name, ylab_txt, show_x) {
  d <- tnk[is.finite(get(col_name)), .(subcluster, val = get(col_name))]
  kw <- kruskal.test(val ~ subcluster, data = d)$p.value
  ymax <- max(d$val, na.rm = TRUE)
  ggplot(d, aes(x = subcluster, y = val, fill = subcluster)) +
    geom_violin(scale = "width", trim = TRUE, colour = "#222222", linewidth = 0.28, alpha = 0.85, width = 0.82) +
    geom_boxplot(width = 0.22, outlier.shape = NA, fill = "white", colour = "#222222", linewidth = 0.28) +
    annotate("text", x = 4.0, y = ymax * 1.07, label = fmt_p_expr(kw), parse = TRUE,
             family = JTM_FONT, size = 2.40, colour = "#111111") +
    scale_fill_manual(values = PAL_SYN_TNK, guide = "none") +
    scale_x_discrete(labels = lbl_tnk) +
    scale_y_continuous(limits = c(0, ymax * 1.15), breaks = pretty_breaks(n = 3)) +
    labs(x = NULL, y = ylab_txt) +
    theme_jtm_open(base_size = 7.8) +
    theme(
      axis.title.y = element_text(size = 7.8, face = "bold"),
      axis.text.y  = element_text(size = 7.0, face = "bold"),
      axis.text.x  = if (show_x) element_text(size = 6.2, face = "bold", angle = 42, hjust = 1) else element_blank(),
      axis.ticks.x = if (show_x) element_line(colour = "#111111", linewidth = 0.35) else element_blank(),
      plot.margin  = if (show_x) margin(2, 4, 4, 6) else margin(8, 4, 2, 6)
    )
}

p_all <- (make_vln("RGS10", "RGS10 expression", FALSE) /
          make_vln("IL7R",  "IL7R expression",  TRUE)) +
  plot_layout(heights = c(0.46, 0.54)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "fig07", "F", width_in = 2.15, height_in = 3.25)
