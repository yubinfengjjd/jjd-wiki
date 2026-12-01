# Atomic Panel Script: Fig 4D — EC 5-block functional gene Z-score heatmap (from unbiased EC Seurat)
# Native pkg: ComplexHeatmap + Seurat (L1)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(Seurat)
  library(ComplexHeatmap)
  library(circlize)
})

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_ec_unbiased.rds"))
pl_vec <- unname(to_paper_label(srt@meta.data$subclusters))

blocks <- list(
  VEGF = c("FLT1","KDR","NRP1","NRP2","TEK","PDGFB"),
  Notch = c("JAG1","EFNB2","HEY1","EPHB4","HES1"),
  Chemokines = c("CXCL10","CCL19","CCL21","CCL3L3","CCL4","CCL4L2","XCL1","CXCL13",
                 "CCL28","CCL22","CCL20","CCL15","CCL16","CCL14","CCL23","CCL11",
                 "CCL17","CCL1","CCL7","CXCL1","CXCL6","CXCL5","CXCL8","CXCL3",
                 "CXCL2","CCL2","CCL8","CCL13","CCL26"),
  MHC = c("HLA-A","HLA-B","HLA-C","MICA","MICB","HLA-DRB5","HLA-DQA1","HLA-DQB1",
          "HLA-DQA2","HLA-DQB2","HLA-DRA","HLA-DRB1","HLA-DPB1","HLA-DPA1"),
  Guidance = c("ROBO1","ROBO4","PLXND1","UNC5B")
)

expr_mat <- GetAssayData(srt, assay = "RNA", layer = "data")
present_blocks <- lapply(blocks, function(gs) intersect(gs, rownames(expr_mat)))
genes_all <- unlist(present_blocks, use.names = FALSE)
blk_fac <- factor(rep(names(present_blocks), lengths(present_blocks)), levels = names(blocks))

# Compute mean expression per subcluster from unbiased EC Seurat object
avg_m <- matrix(0, nrow = length(EC_PAPER_ORDER), ncol = length(genes_all),
                dimnames = list(EC_PAPER_ORDER, genes_all))
sub_expr <- as.matrix(expr_mat[genes_all, , drop = FALSE])
for (cl in EC_PAPER_ORDER) {
  idx <- which(pl_vec == cl)
  if (length(idx) > 0) avg_m[cl, ] <- rowMeans(sub_expr[, idx, drop = FALSE])
}
rm(srt, expr_mat, sub_expr); gc(FALSE)

# Column-wise Z-score clamped to [-1, 1] matching author standardize_fun(..., halfwidth=1)
mat_z <- apply(avg_m, 2, function(v) {
  s <- sd(v)
  if (is.na(s) || s < 1e-8) rep(0, length(v)) else (v - mean(v)) / s
})
rownames(mat_z) <- EC_PAPER_ORDER
mat_z[mat_z > 1] <- 1
mat_z[mat_z < -1] <- -1

col_fun <- circlize::colorRamp2(seq(-1, 1, length.out = 9), PAL_RDBU_REV)

draw_4d <- function() {
  ht <- Heatmap(
    mat_z, name = "Z-scale", col = col_fun,
    cluster_rows = FALSE, cluster_columns = FALSE,
    column_split = blk_fac,
    column_gap = unit(1.8, "mm"),
    column_title = NULL,
    row_names_side = "right",
    column_names_side = "bottom",
    column_names_rot = 90,
    row_names_gp = gpar(fontsize = 7.8, col = "#111111"),
    column_names_gp = gpar(fontsize = 6.6, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 0.75),
    heatmap_legend_param = list(
      title = "Z-scale",
      direction = "horizontal",
      title_position = "leftcenter",
      at = c(-1, -0.5, 0, 0.5, 1),
      labels = fmt_minus(c("-1", "-0.5", "0", "0.5", "1")),
      title_gp = gpar(fontsize = 7.8, fontface = "bold", col = "#111111"),
      labels_gp = gpar(fontsize = 7.0, col = "#111111"),
      legend_width = unit(24, "mm"),
      grid_height = unit(3.0, "mm")
    )
  )
  draw(ht, heatmap_legend_side = "bottom", padding = unit(c(2, 2, 2, 2), "mm"))
}

save_panel_outputs(draw_fn = draw_4d, fig_id = "fig04", panel_id = "D", width_in = 8.95, height_in = 3.30)
cat("[DONE] fig04_D\n")
