#!/usr/bin/env Rscript
# SFig 12C: Synovium T/NK 7 subclusters x 9 frozen markers rose-pink bubble dotplot
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
ms <- fread(file.path(root, "data_small", "s_wave2to4_subcluster_markers_summary.tsv"))
dt <- ms[compartment == "Synovium_TNK"]

cl_map <- c(
  "SynTNK_0" = "IL7R+ T",
  "SynTNK_1" = "CD3E+ T",
  "SynTNK_2" = "RGS10+ T",
  "SynTNK_3" = "Mye-like T",
  "SynTNK_4" = "CD56+CD16- NK",
  "SynTNK_5" = "Low-CD3 T/NK",
  "SynTNK_6" = "CD4+ T"
)
cl_ord <- c("SynTNK_0", "SynTNK_1", "SynTNK_2", "SynTNK_3", "SynTNK_4", "SynTNK_5", "SynTNK_6")
g_ord  <- c("IL7R", "CD3E", "CD4", "CD28", "RGS10", "ANXA1", "NCAM1", "KLRD1", "XCL1")
dt <- dt[subcluster %in% cl_ord & gene %in% g_ord]
dt[, label := factor(unname(cl_map[subcluster]), levels = unname(cl_map[cl_ord]))]
dt[, gene := factor(gene, levels = g_ord)]
cap_v <- quantile(dt$mean_expr, 0.98, na.rm = TRUE)
dt[, avg_cap := pmin(mean_expr, cap_v)]

y_expr <- make_sup_expr_vec(levels(dt$label), bold_face = TRUE)
names(y_expr) <- levels(dt$label)

p <- ggplot(dt, aes(x = gene, y = label, size = pct_exp, colour = avg_cap)) +
  geom_point() +
  scale_y_discrete(labels = y_expr) +
  scale_size_continuous(range = c(0.9, 4.6), breaks = c(25, 50, 75), name = "Percent expressed") +
  scale_colour_gradientn(
    colours = c("#FBEFEF", "#F0B7B4", "#DC7873", "#B93C38"),
    name = "Average expression",
    guide = guide_colorbar(barwidth = unit(18, "mm"), barheight = unit(2.5, "mm"), title.position = "top")
  ) +
  guides(size = guide_legend(title.position = "top", nrow = 1)) +
  labs(x = NULL, y = NULL) +
  theme_jtm_box(base_size = 7.6) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.6, face = "bold"),
    axis.text.y = element_text(size = 7.2, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = element_text(size = 7.0, face = "bold"),
    legend.text = element_text(size = 6.8, face = "bold"),
    legend.margin = margin(0, 4, 0, 4),
    plot.margin = margin(3, 5, 2, 3)
  )

save_panel_pdf_png(p, "sfig12", "C", width_in = 4.36, height_in = 2.95)
