#!/usr/bin/env Rscript
# Fig 7J: Native ComplexHeatmap::Heatmap via jtm_primitives.R::plot_jtm_gene_heatmap()
# Binds ALL 16 detected NK receptor genes across all 6 functional categories (data_small/s6_syn_tnk_fig7j_21genes.tsv, NK_3subset).
# Physical cell aspect ratio locked (~8.4 x 8.6 mm, w/h = 0.98) with bottom-left Scale expression colorbar matching Fig 7J 1:1.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "jtm_primitives.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "s6_syn_tnk_fig7j_21genes.tsv"))
# Bind exact Harmony k-means proxy subclusters inside SynTNK_4 (NK_km3_subcluster; FCGR3A/FCGR3B absent -> no CD16+ claim)
dt <- dt[grouping == "NK_km3_subcluster" & as.logical(present_in_matrix) == TRUE]

# Preserve exact original column order across all 6 functional categories (16/16 detected unique genes)
gene_meta <- unique(dt[, .(col_order, category, gene)])[order(col_order)]
stopifnot(nrow(gene_meta) == 16L, length(unique(gene_meta$category)) == 6L)

cat_levels <- c(
  "Immature",
  "Mature",
  "Activating receptor (HLA independent)",
  "Coreceptor",
  "Inhibitory receptor (HLA dependent)",
  "Inhibitory receptor (HLA independent)"
)
cat_short <- c(
  "Immature"                              = "Immature",
  "Mature"                                = "Mature",
  "Activating receptor (HLA independent)" = "Activating receptor\n(HLA independent)",
  "Coreceptor"                            = "Coreceptor",
  "Inhibitory receptor (HLA dependent)"   = "Inhibitory receptor\n(HLA dependent)",
  "Inhibitory receptor (HLA independent)" = "Inhibitory receptor\n(HLA independent)"
)
cat_cols <- c(
  "Immature"                              = "#9DC591",
  "Mature"                                = "#D5D98C",
  "Activating receptor (HLA independent)" = "#E5B486",
  "Coreceptor"                            = "#7FA9D6",
  "Inhibitory receptor (HLA dependent)"   = "#C8A6D6",
  "Inhibitory receptor (HLA independent)" = "#8CC9BE"
)

row_levels <- c("NK_km3_c1", "NK_km3_c2", "NK_km3_c3")
row_pretty <- c("NK_km3_c1 (NCAM1-hi)", "NK_km3_c2 (NCAM1-lo)", "NK_km3_c3 (IL7R-hi)")

wide <- dcast(dt, cluster ~ gene, value.var = "zscore_expr")
wide[, cluster := factor(cluster, levels = row_levels)]
setorder(wide, cluster)

gene_ord <- gene_meta$gene
mat_z <- as.matrix(wide[, ..gene_ord])
rownames(mat_z) <- row_pretty
mat_z[!is.finite(mat_z)] <- 0
mat_z <- pmin(pmax(mat_z, -1.2), 1.2)

cat_fac <- factor(gene_meta$category, levels = cat_levels)

col_fun <- circlize::colorRamp2(c(-1.2, 0, 1.2), c("#5B84B1", "#F7F7F7", "#D98A82"))

top_ann <- ComplexHeatmap::HeatmapAnnotation(
  Category = ComplexHeatmap::anno_block(
    gp = grid::gpar(fill = unname(cat_cols[cat_levels]), col = "white", lwd = 1.0),
    labels = unname(cat_short[cat_levels]),
    labels_gp = grid::gpar(col = "#111111", fontfamily = JTM_FONT, fontface = "bold", fontsize = 6.6),
    height = grid::unit(7.6, "mm")
  )
)

hm <- plot_jtm_gene_heatmap(
  mat            = mat_z,
  col_fun        = col_fun,
  cell_w_mm      = 8.6,
  cell_h_mm      = 8.8,
  legend_title   = "Scale expression",
  legend_pos     = "bottom_left",
  legend_at      = c(-1, 0, 1),
  legend_labels  = c("\u22121", "0", "1"),
  legend_x_mm    = 3.5,
  legend_y_mm    = 2.2,
  row_side       = "left",
  col_rot        = 45,
  border_col     = NA,
  rect_col       = "white",
  rect_lwd       = 1.0,
  row_font_pt    = 8.2,
  col_font_pt    = 7.8,
  top_annotation = top_ann,
  column_split   = cat_fac,
  column_title   = NULL,
  column_gap     = grid::unit(1.8, "mm")
)

draw_fn <- function() {
  hm$draw(padding = grid::unit(c(2, 3, 2, 3), "mm"))
}

save_panel_pdf_png(NULL, "fig07", "J", width_in = 8.95, height_in = 2.55, draw_fn = draw_fn)
