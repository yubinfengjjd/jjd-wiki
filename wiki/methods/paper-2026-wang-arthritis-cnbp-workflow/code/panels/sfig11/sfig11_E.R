#!/usr/bin/env Rscript
# SFig 11E: PB T/NK disease x 10-subcluster 100% stacked proportion barplot (right y-axis)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
pb <- readRDS(file.path(root, "data_small", "pb_tnk_thin.rds"))
cl_map <- c(
  "PBNK_0" = "IL7R+RGS10+ T", "PBNK_1" = "CD4+IL7R+ T", "PBNK_2" = "CD8A+NKG7+ T",
  "PBNK_3" = "FCGR3A+NCAM1+ NK", "PBNK_4" = "CD8A+GZMB+ T", "PBNK_5" = "CD3D+IL7R+ T",
  "PBNK_6" = "CD4+CD28+ T", "PBNK_7" = "NKG7+GZMB+ T/NK", "PBNK_8" = "Low-CD3 T/NK", "PBNK_9" = "FCGR3A+GNLY+ NK"
)
ord <- paste0("PBNK_", 0:9)
dis_ord <- c("AS", "GA", "Healthy", "JIA", "JIA+TNF", "PsA", "RA", "Healthy+TNF")

dt <- data.table(disease = as.character(pb$meta$disease), subcluster = as.character(pb$meta$subcluster))
dt <- dt[disease %in% dis_ord & subcluster %in% ord]
agg <- dt[, .N, by = .(disease, subcluster)]
agg[, prop := N / sum(N), by = disease]
agg[, disease := factor(disease, levels = dis_ord)]
agg[, label := factor(unname(cl_map[subcluster]), levels = unname(cl_map[ord]))]

pal_10 <- setNames(c("#D4B5D8", "#F2B6B0", "#E8DD94", "#A4CBE4", "#8AC98E",
                     "#B8C798", "#F1B982", "#C9B3E0", "#B5D6C8", "#759DC8"), levels(agg$label))
lbl_expr <- make_sup_expr_vec(levels(agg$label), bold_face = TRUE)
names(lbl_expr) <- levels(agg$label)

p <- ggplot(agg, aes(x = disease, y = prop, fill = label)) +
  geom_col(width = 0.78, colour = NA) +
  scale_fill_manual(values = pal_10, labels = lbl_expr, name = NULL) +
  scale_y_continuous(position = "right", limits = c(0, 1.001), breaks = c(0, 0.25, 0.5, 0.75, 1),
                     labels = sprintf("%.2f", c(0, 0.25, 0.5, 0.75, 1)), expand = c(0, 0)) +
  guides(fill = guide_legend(ncol = 1, override.aes = list(size = 2.4))) +
  labs(x = NULL, y = NULL) +
  theme_jtm_open(base_size = 7.6) +
  theme(
    axis.line.y.left = element_blank(),
    axis.ticks.y.left = element_blank(),
    axis.line.y.right = element_line(colour = "#111111", linewidth = 0.55),
    axis.ticks.y.right = element_line(colour = "#111111", linewidth = 0.55),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.2, face = "bold"),
    axis.text.y.right = element_text(size = 7.2, face = "bold"),
    legend.position = "right",
    legend.key.size = unit(2.6, "mm"),
    legend.text = element_text(size = 6.4, face = "bold"),
    plot.margin = margin(3, 3, 2, 4)
  )

save_panel_pdf_png(p, "sfig11", "E", width_in = 3.85, height_in = 2.40)
