#!/usr/bin/env Rscript
# SFig 11N: Side-by-side 1-gene bubble dotplots: PB Myeloid CD86 (left) & PB T/NK CD28 (right)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
  library(patchwork)
})

root <- resolve_paper_root()
pbm <- readRDS(file.path(root, "data_small", "pb_mye_thin.rds"))
pbt <- readRDS(file.path(root, "data_small", "pb_tnk_thin.rds"))

mye_map <- c(
  "PBMye_0" = "CD14+ mono 0", "PBMye_1" = "S100A8+ mono 1", "PBMye_2" = "CD16+ mono 2",
  "PBMye_3" = "HLA+ mono 3", "PBMye_4" = "IFN mono 4", "PBMye_5" = "IL1B+ mono 5",
  "PBMye_6" = "EML4+ mono 6", "PBMye_7" = "cDC2 7", "PBMye_8" = "CD93+ mono 8",
  "PBMye_9" = "Platelet-mono 9", "PBMye_10" = "CNBP+ macrophage", "PBMye_11" = "pDC 11"
)
tnk_map <- c(
  "PBNK_0" = "IL7R+RGS10+ T", "PBNK_1" = "CD4+IL7R+ T", "PBNK_2" = "CD8A+NKG7+ T",
  "PBNK_3" = "FCGR3A+NCAM1+ NK", "PBNK_4" = "CD8A+GZMB+ T", "PBNK_5" = "CD3D+IL7R+ T",
  "PBNK_6" = "CD4+CD28+ T", "PBNK_7" = "NKG7+GZMB+ T/NK", "PBNK_8" = "Low-CD3 T/NK", "PBNK_9" = "FCGR3A+GNLY+ NK"
)

make_1gene_dot <- function(obj, gene, cl_map) {
  x <- as.numeric(obj$expr_key[gene, ])
  cl <- as.character(obj$meta$subcluster)
  ord <- names(cl_map)
  dt <- rbindlist(lapply(ord, function(k) {
    m <- cl == k
    data.table(subcluster = k, gene = gene, avg_expr = mean(x[m]), pct_exp = 100 * mean(x[m] > 0))
  }))
  dt[, label := factor(unname(cl_map[subcluster]), levels = unname(cl_map[ord]))]
  y_expr <- make_sup_expr_vec(levels(dt$label), bold_face = TRUE)
  names(y_expr) <- levels(dt$label)

  ggplot(dt, aes(x = gene, y = label, size = pct_exp, fill = avg_expr)) +
    geom_point(shape = 21, colour = "#222222", stroke = 0.45) +
    scale_y_discrete(labels = y_expr) +
    scale_size_continuous(range = c(1.0, 5.0), breaks = pretty_breaks(n = 3), name = "Percent\nexpressed") +
    scale_fill_gradientn(
      colours = c("#F2F5FA", "#B2C8E8", "#5A80C2"),
      name = "Average\nexpression",
      guide = guide_colorbar(barwidth = unit(2.5, "mm"), barheight = unit(14, "mm"))
    ) +
    labs(x = NULL, y = NULL) +
    theme_jtm_open(base_size = 7.4) +
    theme(
      axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.6, face = "bold"),
      axis.text.y = element_text(size = 6.6, face = "bold"),
      legend.position = "right",
      legend.title = element_text(size = 6.6, face = "bold"),
      legend.text = element_text(size = 6.4, face = "bold"),
      plot.margin = margin(3, 3, 3, 3)
    )
}

p_all <- (make_1gene_dot(pbm, "CD86", mye_map) | make_1gene_dot(pbt, "CD28", tnk_map)) +
  plot_layout(widths = c(1, 1)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig11", "N", width_in = 4.40, height_in = 3.10)
