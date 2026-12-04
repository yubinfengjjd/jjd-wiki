#!/usr/bin/env Rscript
# SFig 6G: Native ComplexHeatmap::Heatmap of 8-fold Synovium Myeloid LODO AUROC (0.1/0.2/0.3, s6_lodo_metrics.tsv)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s6_lodo_metrics.tsv"))[compartment == "Synovium_Myeloid"]
wide <- dcast(dt, log2fc_thr ~ heldout_dataset, value.var = "auroc")
wide <- wide[order(-log2fc_thr)]
col_ord <- c("GSE216883", "GSE200815", "GSE181082", "GSE161500", "GSE155527", "GSE152805", "E-MTAB-8207", "E-MTAB-10948")
col_ord <- col_ord[col_ord %in% names(wide)]

mat <- as.matrix(wide[, ..col_ord])
rownames(mat) <- sprintf("%.1f", wide$log2fc_thr)
colnames(mat) <- col_ord

col_fun <- circlize::colorRamp2(c(0, 0.5, 0.75, 1.0), c("#FFFFFF", "#C6D9EC", "#709AC7", "#325C8F"))

ht <- ComplexHeatmap::Heatmap(
  mat,
  name = "Area under curve",
  col = col_fun,
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  column_title = "Synovium",
  column_title_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.8, col = "#111111"),
  row_title = "Log2 fold change",
  row_title_side = "right",
  row_title_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.6, col = "#111111"),
  row_names_side = "right",
  row_names_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.6, col = "#111111"),
  column_names_rot = 42,
  column_names_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.0, col = "#111111"),
  rect_gp = grid::gpar(col = "white", lwd = 0.9),
  cell_fun = function(j, i, x, y, width, height, fill) {
    grid::grid.text(sprintf("%.3f", mat[i, j]), x, y,
                    gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 6.2, col = "#111111"))
  },
  heatmap_legend_param = list(
    direction = "horizontal",
    title_position = "topcenter",
    title_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.6),
    labels_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.2),
    at = c(0, 0.5, 1),
    labels = c("0.0", "0.5", "1.0"),
    legend_width = grid::unit(28, "mm"),
    grid_height = grid::unit(2.6, "mm"),
    border = "#222222"
  )
)

draw_fn <- function() {
  ComplexHeatmap::draw(
    ht,
    heatmap_legend_side = "bottom",
    align_heatmap_legend = "heatmap_center",
    padding = grid::unit(c(2, 4, 2, 4), "mm")
  )
}

save_panel_pdf_png(NULL, "sfig06", "G", width_in = 4.45, height_in = 2.80, draw_fn = draw_fn)
