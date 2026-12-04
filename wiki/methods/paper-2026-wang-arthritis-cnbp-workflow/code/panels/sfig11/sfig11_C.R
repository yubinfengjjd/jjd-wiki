#!/usr/bin/env Rscript
# SFig 11C: PB T/NK 10 subclusters x 16 frozen T/NK markers blue bubble dotplot
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
})

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_tnk_thin.rds"))
ek <- pb$expr_key
cl <- as.character(pb$meta$subcluster)

cl_map <- c(
  "PBNK_0" = "IL7R+RGS10+ T",
  "PBNK_1" = "CD4+IL7R+ T",
  "PBNK_2" = "CD8A+NKG7+ T",
  "PBNK_3" = "FCGR3A+NCAM1+ NK",
  "PBNK_4" = "CD8A+GZMB+ T",
  "PBNK_5" = "CD3D+IL7R+ T",
  "PBNK_6" = "CD4+CD28+ T",
  "PBNK_7" = "NKG7+GZMB+ T/NK",
  "PBNK_8" = "Low-CD3 T/NK",
  "PBNK_9" = "FCGR3A+GNLY+ NK"
)
ord <- paste0("PBNK_", 0:9)
genes <- c("CD3D", "CD4", "IL7R", "CD28", "CD27", "RGS10", "CXCR4", "CD8A", "CCL5",
           "KLRD1", "NKG7", "GNLY", "PRF1", "GZMB", "NCAM1", "FCGR3A")

rows <- list(); idx <- 1L
for (g in genes) {
  x <- as.numeric(ek[g, ])
  for (k in ord) {
    m <- cl == k
    rows[[idx]] <- data.table(subcluster = k, gene = g, avg_expr = mean(x[m]), pct_exp = 100 * mean(x[m] > 0))
    idx <- idx + 1L
  }
}
dot_dt <- rbindlist(rows)
dot_dt[, label := factor(unname(cl_map[subcluster]), levels = unname(cl_map[ord]))]
dot_dt[, gene := factor(gene, levels = genes)]
cap_v <- quantile(dot_dt$avg_expr, 0.98, na.rm = TRUE)
dot_dt[, avg_cap := pmin(avg_expr, cap_v)]

y_expr <- make_sup_expr_vec(levels(dot_dt$label), bold_face = TRUE)
names(y_expr) <- levels(dot_dt$label)

p <- ggplot(dot_dt, aes(x = gene, y = label, size = pct_exp, colour = avg_cap)) +
  geom_point() +
  scale_y_discrete(labels = y_expr) +
  scale_size_continuous(range = c(0.6, 3.8), breaks = c(25, 50, 75), name = "Percent expressed") +
  scale_colour_gradientn(
    colours = c("#EEF3FA", "#A7C4E5", "#5B88C4", "#234982"),
    name = "Average expression",
    guide = guide_colorbar(barwidth = unit(18, "mm"), barheight = unit(2.5, "mm"), title.position = "top")
  ) +
  guides(size = guide_legend(title.position = "top", nrow = 1)) +
  labs(x = NULL, y = NULL) +
  theme_jtm_box(base_size = 7.4) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.0, face = "bold"),
    axis.text.y = element_text(size = 6.8, face = "bold"),
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = element_text(size = 6.8, face = "bold"),
    legend.text = element_text(size = 6.6, face = "bold"),
    legend.margin = margin(0, 4, 0, 4),
    plot.margin = margin(3, 5, 2, 3)
  )

save_panel_pdf_png(p, "sfig11", "C", width_in = 4.98, height_in = 2.85)
