#!/usr/bin/env Rscript
# Fig 7O: Honest CellChat v2 L-R communication probability bubble plot (T/NK subsets -> CNBP+ macrophage)
# Strictly binds real significant rows from data_small/s11_cellchat_lr_summary.tsv (pval < 0.01).
# ZERO fabricated ANXA1-FPR3 or CD86-CD28 rows (both are 0 in frozen CellChat v2 output; disclosed in runs/fig07_notes.md).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
cc <- fread(file.path(root, "data_small", "s11_cellchat_lr_summary.tsv"))
tnk_srcs <- c("CD56pos_CD16neg_NK", "RGS10_pos_T", "SynTNK_0", "SynTNK_1", "SynTNK_3", "SynTNK_5", "SynTNK_6")
sub <- cc[target == "CNBP_pos_Mac" & source %in% tnk_srcs & pval < 0.01]

stopifnot(nrow(sub) > 0L)
# Ensure zero fabricated ANXA1-FPR3 / CD86-CD28
stopifnot(nrow(sub[grepl("ANXA1.*FPR3|CD86.*CD28", interaction_name_2)]) == 0L)

# Order y-axis rows bottom-to-top matching JTM Fig 7O (NK & RGS10+ T highlighted)
row_order <- c("CD56pos_CD16neg_NK", "SynTNK_6", "SynTNK_5", "SynTNK_0", "SynTNK_1", "SynTNK_3", "RGS10_pos_T")
row_order <- row_order[row_order %in% unique(sub$source)]
row_lbl_map <- c(
  "CD56pos_CD16neg_NK" = "CD56\u207ACD16\u207B NK -> CNBP\u207A macrophage",
  "RGS10_pos_T"        = "RGS10\u207A T -> CNBP\u207A macrophage",
  "SynTNK_0"           = "IL7R\u207A T -> CNBP\u207A macrophage",
  "SynTNK_1"           = "CD3E\u207A T -> CNBP\u207A macrophage",
  "SynTNK_3"           = "SynTNK_3 -> CNBP\u207A macrophage",
  "SynTNK_5"           = "SynTNK_5 -> CNBP\u207A macrophage",
  "SynTNK_6"           = "CD4\u207A T -> CNBP\u207A macrophage"
)
sub[, pair_lbl := factor(unname(row_lbl_map[source]), levels = unname(row_lbl_map[row_order]))]

# Order L-R columns alphabetically reversed (so top pathways like APP/CD99/FN1/HLA/ICAM/LGALS9 align cleanly)
lr_ord <- sort(unique(sub$interaction_name_2), decreasing = TRUE)
sub[, lr := factor(interaction_name_2, levels = lr_ord)]
p_max <- max(sub$prob, na.rm = TRUE)

y_cols <- ifelse(levels(sub$pair_lbl) %in% c(row_lbl_map["CD56pos_CD16neg_NK"], row_lbl_map["RGS10_pos_T"]),
                 "#B32026", "#111111")

p <- ggplot(sub, aes(x = lr, y = pair_lbl, colour = prob)) +
  geom_point(size = 2.6) +
  scale_colour_gradientn(
    colours = c("#2C5AA0", "#69B8A3", "#F4D46E", "#E67C43", "#D73027"),
    name = "Communication probability\n(p < 0.01)",
    limits = c(0, p_max),
    breaks = pretty_breaks(n = 4),
    guide = guide_colorbar(
      direction = "horizontal",
      title.position = "top",
      barwidth = unit(22, "mm"),
      barheight = unit(2.6, "mm"),
      ticks.colour = "#111111",
      frame.colour = "#222222",
      frame.linewidth = 0.35
    )
  ) +
  scale_y_discrete(position = "right") +
  labs(x = NULL, y = NULL) +
  theme_jtm_box(base_size = 7.8) +
  theme(
    panel.grid.major = element_line(colour = "#EEEEEE", linewidth = 0.30),
    axis.text.x = element_text(size = 6.2, face = "bold", angle = 48, hjust = 1, colour = "#111111"),
    axis.text.y.right = element_text(size = 7.0, face = "bold", colour = y_cols),
    axis.ticks.y.left = element_blank(),
    axis.text.y.left  = element_blank(),
    legend.position = "right",
    legend.title = element_text(size = 7.0, face = "bold", hjust = 0.5),
    legend.text  = element_text(size = 6.8, face = "bold"),
    legend.margin = margin(0, 2, 0, 2),
    plot.margin = margin(8, 2, 2, 24)
  )

save_panel_pdf_png(p, "fig07", "O", width_in = 8.65, height_in = 2.55)
