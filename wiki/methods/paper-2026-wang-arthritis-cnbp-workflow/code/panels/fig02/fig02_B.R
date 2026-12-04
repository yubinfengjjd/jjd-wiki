#!/usr/bin/env Rscript
# Fig 2B: ComplexHeatmap Log2(Ro/e) + Top Sample Composition bar + Left % Among Myeloid bar
# Reuses roe-centered-colorbar-heatmap / cellphonedb-marginal-bar-heatmap skeleton; 100% JTM 2026 skin
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
})

root <- resolve_paper_root()
roe_list <- readRDS(file.path(root, "data_small", "roe_tables.rds"))
pbm <- readRDS(file.path(root, "data_small", "pb_mye_thin.rds"))

roe_raw <- roe_list$PB_Myeloid$roe
rownames(roe_raw) <- ifelse(rownames(roe_raw) == "Healthy+TNF", "TNF", rownames(roe_raw))

dis_ord <- intersect(c("AS", "PsA", "RA", "Healthy", "TNF", "JIA", "JIA+TNF", "GA"), rownames(roe_raw))
# Put CNBP+ mono (PBMye_10) first like original Fig 2B, then remaining ordered by total cells
col_ord <- c("PBMye_10", setdiff(PB_MYE_LEVELS, "PBMye_10"))
col_ord <- col_ord[col_ord %in% colnames(roe_raw)]

roe_mat <- roe_raw[dis_ord, col_ord, drop = FALSE]
log2_mat <- ifelse(roe_mat <= 0, NA_real_, log2(roe_mat))
# Cap display range cleanly at [-2, 4] matching JTM Fig 2B colorbar (-2..0..2..4)
log2_disp <- pmax(pmin(log2_mat, 4.0), -2.0)

# Build composition matrices from frozen pb_mye_thin$meta
meta <- data.frame(
  disease = ifelse(as.character(pbm$meta$disease) == "Healthy+TNF", "TNF", as.character(pbm$meta$disease)),
  subcluster = as.character(pbm$meta$subcluster),
  stringsAsFactors = FALSE
)
rm(pbm); invisible(gc(FALSE))

cnt_mat <- table(factor(meta$disease, levels = dis_ord), factor(meta$subcluster, levels = col_ord))
# Top bar: Sample composition per subcluster (columns sum to 1)
top_prop <- apply(cnt_mat, 2, function(x) if (sum(x) > 0) x / sum(x) else rep(0, length(x)))
top_prop <- t(top_prop) # nrow = n_col (subclusters), ncol = n_dis (diseases)

# Left bar: % Among myeloid per disease (rows sum to 1)
left_prop <- t(apply(cnt_mat, 1, function(x) if (sum(x) > 0) x / sum(x) else rep(0, length(x))))

col_fun <- circlize::colorRamp2(c(-2, 0, 2, 4), c("#7FB07B", "#F5F5F5", "#EE9B8F", "#DF5A4E"))
col_lbls <- make_sup_expr_vec(PB_MYE_SHORT[col_ord], bold_face = TRUE)

top_ha <- HeatmapAnnotation(
  comp = anno_barplot(
    top_prop,
    gp = gpar(fill = unname(PAL_DISEASE[dis_ord]), col = NA),
    bar_width = 0.85,
    border = FALSE,
    axis_param = list(
      side = "right",
      at = c(0, 0.25, 0.50, 0.75, 1.00),
      labels = c("0.00", "0.25", "0.50", "0.75", "1.00"),
      gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.5, col = "#111111")
    )
  ),
  annotation_name_gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.5, col = "#111111"),
  annotation_label = "Sample composition",
  annotation_name_side = "right",
  annotation_name_rot = 270,
  height = unit(20, "mm")
)

left_ha <- rowAnnotation(
  mye_pct = anno_barplot(
    left_prop,
    gp = gpar(fill = unname(PAL_PB_MYE[col_ord]), col = NA),
    bar_width = 0.82,
    border = FALSE,
    axis_param = list(
      at = c(0, 0.50, 1.00),
      labels = c("0.00", "0.50", "1.00"),
      gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.2, col = "#111111")
    )
  ),
  annotation_label = "% Among myeloid",
  annotation_name_side = "bottom",
  annotation_name_rot = 0,
  annotation_name_offset = unit(5.5, "mm"),
  annotation_name_gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.0, col = "#111111"),
  width = unit(26, "mm")
)

ht <- Heatmap(
  log2_disp,
  name = "Log2(R o/e)",
  col = col_fun,
  na_col = "#C8C8C8",
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  rect_gp = gpar(col = "white", lwd = 0.9),
  row_names_side = "right",
  row_names_gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.4, col = "#111111"),
  column_labels = col_lbls,
  column_names_rot = 45,
  column_names_max_height = unit(24, "mm"),
  column_names_gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.6, col = "#111111"),
  top_annotation = top_ha,
  left_annotation = left_ha,
  show_heatmap_legend = FALSE
)

lgd_roe <- Legend(
  col_fun = col_fun,
  title = "Log2(R o/e)",
  at = c(-2, 0, 2, 4),
  labels = fmt_minus(c("-2", "0", "2", "4")),
  direction = "horizontal",
  legend_width = unit(28, "mm"),
  grid_height = unit(3.2, "mm"),
  title_gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 8.2, col = "#111111"),
  labels_gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.5, col = "#111111"),
  border = "#333333"
)

lgd_na <- Legend(
  labels = "NA",
  legend_gp = gpar(fill = "#C8C8C8", col = "#333333", lwd = 0.5),
  grid_width = unit(3.5, "mm"),
  grid_height = unit(3.2, "mm"),
  labels_gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.5, col = "#111111")
)

lgd_dis <- Legend(
  labels = dis_ord,
  legend_gp = gpar(fill = unname(PAL_DISEASE[dis_ord]), col = NA),
  ncol = 2,
  grid_width = unit(3.0, "mm"),
  grid_height = unit(3.0, "mm"),
  labels_gp = gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.5, col = "#111111")
)

draw_fn <- function() {
  grid.newpage()
  draw(ht, padding = unit(c(14, 4, 4, 5), "mm"), newpage = FALSE)
  # Place compact condition legend in top-left open corner (matching original Fig 2B)
  draw(lgd_dis, x = unit(0.03, "npc"), y = unit(0.96, "npc"), just = c("left", "top"))
  # Place horizontal Log2(R o/e) colorbar + NA swatch cleanly in bottom-left
  draw(packLegend(lgd_roe, lgd_na, direction = "horizontal", gap = unit(3.5, "mm")),
       x = unit(0.03, "npc"), y = unit(0.02, "npc"), just = c("left", "bottom"))
}

save_panel_pdf_png(NULL, "fig02", "B", width_in = 5.20, height_in = 4.25, draw_fn = draw_fn)
