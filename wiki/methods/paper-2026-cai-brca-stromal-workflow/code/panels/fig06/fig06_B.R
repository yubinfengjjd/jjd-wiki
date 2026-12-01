# Atomic Panel Script: Fig 6B — CellPhoneDB v5 Stromal (36 cols: Fib|EC|Mural) x TME interaction heatmap
# Native pkg: ComplexHeatmap (L1)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
})

df <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "fig6b_cpdb_tme_stromal_counts.tsv"),
                 check.names = FALSE)
df$src_pl <- to_paper_label(df$SOURCE)
df$tgt_pl <- to_paper_label(df$TARGET)

wide <- df %>%
  group_by(src_pl, tgt_pl) %>%
  summarise(cnt = sum(count, na.rm = TRUE), .groups = "drop") %>%
  pivot_wider(names_from = tgt_pl, values_from = cnt, values_fill = 0)
full_mat <- as.matrix(wide[, setdiff(colnames(wide), "src_pl"), drop = FALSE])
rownames(full_mat) <- wide$src_pl

stromal_cols <- c(
  intersect(FIB_PAPER_ORDER, colnames(full_mat)),
  intersect(EC_PAPER_ORDER, colnames(full_mat)),
  intersect(MURAL_PAPER_ORDER, colnames(full_mat))
)
tme_rows <- setdiff(rownames(full_mat), stromal_cols)
mat <- full_mat[tme_rows, stromal_cols, drop = FALSE]
# Sort TME rows by descending total interactions matching original Fig 6B (Macrophage/Myeloid top)
mat <- mat[order(rowSums(mat), decreasing = TRUE), , drop = FALSE]

col_lineage <- factor(
  c(rep("Fib", sum(stromal_cols %in% FIB_PAPER_ORDER)),
    rep("EC", sum(stromal_cols %in% EC_PAPER_ORDER)),
    rep("Mural cell", sum(stromal_cols %in% MURAL_PAPER_ORDER))),
  levels = c("Fib", "EC", "Mural cell")
)

col_totals <- colSums(mat) / 1000
row_totals <- rowSums(mat) / 1000
q98 <- max(quantile(mat, 0.98, na.rm = TRUE), 50)
col_fun <- circlize::colorRamp2(c(0, q98 * 0.45, q98), c("#7570B3", "#FFFFFF", "#D95F02"))

top_ha <- HeatmapAnnotation(
  tot_col = anno_barplot(
    col_totals,
    gp = gpar(fill = "#737373", col = "#222222", lwd = 0.4),
    border = TRUE,
    axis_param = list(gp = gpar(fontsize = 6.5, col = "#111111"), at = pretty(c(0, max(col_totals)), n = 2)),
    height = unit(0.48, "in")
  ),
  show_annotation_name = FALSE
)

right_ha <- rowAnnotation(
  tot_row = anno_barplot(
    row_totals,
    gp = gpar(fill = "#737373", col = "#222222", lwd = 0.4),
    border = TRUE,
    axis_param = list(gp = gpar(fontsize = 6.5, col = "#111111"), at = pretty(c(0, max(row_totals)), n = 2)),
    width = unit(0.62, "in")
  ),
  show_annotation_name = FALSE
)

draw_6b <- function() {
  ht <- Heatmap(
    mat, name = "interactions", col = col_fun,
    cluster_rows = FALSE, cluster_columns = FALSE,
    column_split = col_lineage,
    column_gap = unit(1.6, "mm"),
    column_title_side = "bottom",
    column_title_gp = gpar(fontsize = 8.6, fontface = "bold", col = "#111111"),
    top_annotation = top_ha,
    right_annotation = right_ha,
    row_names_side = "right",
    column_names_side = "bottom",
    column_names_rot = 90,
    row_names_gp = gpar(fontsize = 7.4, col = "#111111"),
    column_names_gp = gpar(fontsize = 6.4, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 0.65),
    heatmap_legend_param = list(
      title = "interactions",
      title_gp = gpar(fontsize = 7.6, fontface = "bold", col = "#111111"),
      labels_gp = gpar(fontsize = 7.0, col = "#111111"),
      legend_height = unit(20, "mm"),
      grid_width = unit(3.0, "mm")
    )
  )
  draw(ht, heatmap_legend_side = "right", padding = unit(c(2, 2, 4, 2), "mm"))
  grid.text(paste0("Total number of\ninteractions 10", SUP_3),
            x = unit(0.90, "npc"), y = unit(0.955, "npc"),
            gp = gpar(fontsize = 6.8, col = "#111111"))
}

save_panel_outputs(draw_fn = draw_6b, fig_id = "fig06", panel_id = "B", width_in = 7.72, height_in = 5.36)
cat("[DONE] fig06_B\n")
