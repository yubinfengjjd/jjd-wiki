#!/usr/bin/env Rscript
# SFig 4A: Native ComplexHeatmap::Heatmap of 7-fold PB Myeloid LODO AUROC (Log2FC 0.1/0.2/0.3)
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
dt <- fread(file.path(root, "data_small", "s6_lodo_metrics.tsv"))[compartment == "PB_Myeloid"]
wide <- dcast(dt, heldout_dataset ~ log2fc_thr, value.var = "auroc")
row_ord <- c("GSE216883", "GSE211783", "GSE207633", "GSE205095", "GSE159117", "E-MTAB-8207", "E-MTAB-10948")
row_ord <- row_ord[row_ord %in% wide$heldout_dataset]
wide <- wide[match(row_ord, heldout_dataset)]

mat <- as.matrix(wide[, c("0.1", "0.2", "0.3"), with = FALSE])
rownames(mat) <- wide$heldout_dataset
colnames(mat) <- c("0.1", "0.2", "0.3")

col_fun <- circlize::colorRamp2(c(0, 0.5, 0.75, 1.0), c("#FFFFFF", "#E8B8B4", "#CD6A64", "#AE2E29"))

ht <- ComplexHeatmap::Heatmap(
  mat,
  name = "Area under curve",
  col = col_fun,
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  column_title = "Peripheral blood",
  column_title_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 9.0, col = "#111111"),
  row_names_side = "left",
  row_names_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.0, col = "#111111"),
  column_names_rot = 0,
  column_names_centered = TRUE,
  column_names_max_height = grid::unit(9, "mm"),
  column_names_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.2, col = "#111111"),
  rect_gp = grid::gpar(col = "white", lwd = 1.0),
  cell_fun = function(j, i, x, y, width, height, fill) {
    grid::grid.text(sprintf("%.3f", mat[i, j]), x, y,
                    gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.8, col = "#111111"))
  },
  heatmap_legend_param = list(
    direction = "horizontal",
    title_position = "topcenter",
    title_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.0),
    labels_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.6),
    at = c(0, 1),
    labels = c("0.0", "1.0"),
    legend_width = grid::unit(24, "mm"),
    grid_height = grid::unit(2.8, "mm"),
    border = "#222222"
  )
)

draw_fn <- function() {
  ComplexHeatmap::draw(
    ht,
    heatmap_legend_side = "bottom",
    align_heatmap_legend = "heatmap_center",
    padding = grid::unit(c(4, 2, 3, 2), "mm")
  )
  grid::grid.text("Log2 fold change", x = grid::unit(0.66, "npc"), y = grid::unit(0.118, "npc"),
                  gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.0, col = "#111111"))
}

save_panel_pdf_png(NULL, "sfig04", "A", width_in = 2.85, height_in = 5.40, draw_fn = draw_fn)
