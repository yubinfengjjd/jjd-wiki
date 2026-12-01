# Atomic Panel Script: Fig 5D — Mural 2-block Chemokines | MHC Z-score heatmap (from unbiased Mural Seurat)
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

srt <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "seurat_mural_unbiased.rds"))
pl_vec <- unname(to_paper_label(srt@meta.data$subclusters))

blocks <- list(
  Chemokines = c("CCL23","CCL17","CCL26","CXCL9","CXCL10","CXCL11","CCL8","CCL18","CCL19","CCL21",
                 "CCL2","CCL3L3","CCL3","CCL11","CCL22","CCL16","CXCL6","CXCL1","CXCL2","CXCL8",
                 "CCL20","CXCL5","CCL4","CCL4L2","CXCL13","CCL24","CCL14","CCL28","XCL1","CCL15"),
  MHC = c("HLA-A","HLA-B","HLA-C","MICA","MICB","HLA-DRB5","HLA-DQA1","HLA-DQB1",
          "HLA-DQA2","HLA-DQB2","HLA-DRA","HLA-DRB1","HLA-DPB1","HLA-DPA1")
)

expr_mat <- GetAssayData(srt, assay = "RNA", layer = "data")
present_blocks <- lapply(blocks, function(gs) intersect(gs, rownames(expr_mat)))
genes_all <- unlist(present_blocks, use.names = FALSE)
blk_fac <- factor(rep(names(present_blocks), lengths(present_blocks)), levels = names(blocks))

avg_m <- matrix(0, nrow = length(MURAL_PAPER_ORDER), ncol = length(genes_all),
                dimnames = list(MURAL_PAPER_ORDER, genes_all))
sub_expr <- as.matrix(expr_mat[genes_all, , drop = FALSE])
for (cl in MURAL_PAPER_ORDER) {
  idx <- which(pl_vec == cl)
  if (length(idx) > 0) avg_m[cl, ] <- rowMeans(sub_expr[, idx, drop = FALSE])
}
rm(srt, expr_mat, sub_expr); gc(FALSE)

mat_z <- apply(avg_m, 2, function(v) {
  s <- sd(v)
  if (is.na(s) || s < 1e-8) rep(0, length(v)) else (v - mean(v)) / s
})
rownames(mat_z) <- MURAL_PAPER_ORDER
mat_z[mat_z > 1] <- 1
mat_z[mat_z < -1] <- -1

col_fun <- circlize::colorRamp2(seq(-1, 1, length.out = 9), PAL_RDBU_REV)

draw_5d <- function() {
  ht <- Heatmap(
    mat_z, name = "Z-scale", col = col_fun,
    cluster_rows = FALSE, cluster_columns = FALSE,
    column_split = blk_fac,
    column_gap = unit(2.2, "mm"),
    column_title = NULL,
    row_names_side = "right",
    column_names_side = "bottom",
    column_names_rot = 90,
    row_names_gp = gpar(fontsize = 8.0, col = "#111111"),
    column_names_gp = gpar(fontsize = 7.0, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 0.85),
    heatmap_legend_param = list(
      title = "Z-scale",
      at = c(-1, -0.5, 0, 0.5, 1),
      labels = fmt_minus(c("-1", "-0.5", "0", "0.5", "1")),
      title_gp = gpar(fontsize = 7.8, fontface = "bold", col = "#111111"),
      labels_gp = gpar(fontsize = 7.0, col = "#111111"),
      legend_height = unit(18, "mm"),
      grid_width = unit(3.0, "mm")
    )
  )
  draw(ht, heatmap_legend_side = "right", padding = unit(c(2, 2, 2, 2), "mm"))
}

save_panel_outputs(draw_fn = draw_5d, fig_id = "fig05", panel_id = "D", width_in = 8.64, height_in = 3.08)
cat("[DONE] fig05_D\n")
