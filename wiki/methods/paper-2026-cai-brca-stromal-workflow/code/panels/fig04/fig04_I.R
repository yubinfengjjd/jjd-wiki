# Atomic Panel Script: Fig 4I — CellPhoneDB v5 EC x Stromal interaction count heatmap + top/right barplots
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

df <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "fig4i_cpdb_ec_stromal_counts.tsv"),
                 check.names = FALSE)
df$src_pl <- to_paper_label(df$SOURCE)
df$tgt_pl <- to_paper_label(df$TARGET)

# Symmetrize / pivot 12 EC rows x 36 Stromal cols
wide <- df %>%
  group_by(src_pl, tgt_pl) %>%
  summarise(cnt = sum(count, na.rm = TRUE), .groups = "drop") %>%
  pivot_wider(names_from = tgt_pl, values_from = cnt, values_fill = 0)

full_mat <- as.matrix(wide[, setdiff(colnames(wide), "src_pl"), drop = FALSE])
rownames(full_mat) <- wide$src_pl

ec_rows <- intersect(EC_PAPER_ORDER, rownames(full_mat))
all_cols <- intersect(c(FIB_PAPER_ORDER, EC_PAPER_ORDER, MURAL_PAPER_ORDER), colnames(full_mat))
mat <- full_mat[ec_rows, all_cols, drop = FALSE]

# Order rows and cols by total interaction count (matching author visual gradient)
row_ord <- order(rowSums(mat), decreasing = FALSE)
col_ord <- order(colSums(mat), decreasing = TRUE)
mat <- mat[row_ord, col_ord, drop = FALSE]

col_totals <- colSums(mat) / 1000
row_totals <- rowSums(mat) / 1000

q95 <- max(quantile(mat, 0.98, na.rm = TRUE), 50)
col_fun <- circlize::colorRamp2(c(0, q95 * 0.45, q95), c("#7570B3", "#FFFFFF", "#D95F02"))

top_ha <- HeatmapAnnotation(
  tot_col = anno_barplot(
    col_totals,
    gp = gpar(fill = "#737373", col = "#222222", lwd = 0.4),
    border = TRUE,
    axis_param = list(gp = gpar(fontsize = 6.2, col = "#111111"), at = pretty(c(0, max(col_totals)), n = 2)),
    height = unit(0.42, "in")
  ),
  show_annotation_name = FALSE
)

right_ha <- rowAnnotation(
  tot_row = anno_barplot(
    row_totals,
    gp = gpar(fill = "#737373", col = "#222222", lwd = 0.4),
    border = TRUE,
    axis_param = list(gp = gpar(fontsize = 6.2, col = "#111111"), at = pretty(c(0, max(row_totals)), n = 2)),
    width = unit(0.55, "in")
  ),
  show_annotation_name = FALSE
)

draw_4i <- function() {
  ht <- Heatmap(
    mat, name = "interactions", col = col_fun,
    cluster_rows = FALSE, cluster_columns = FALSE,
    top_annotation = top_ha,
    right_annotation = right_ha,
    row_names_side = "right",
    column_names_side = "bottom",
    column_names_rot = 90,
    row_names_gp = gpar(fontsize = 6.8, col = "#111111"),
    column_names_gp = gpar(fontsize = 6.0, col = "#111111"),
    rect_gp = gpar(col = "white", lwd = 0.65),
    heatmap_legend_param = list(
      title = "interactions",
      title_gp = gpar(fontsize = 7.4, fontface = "bold", col = "#111111"),
      labels_gp = gpar(fontsize = 6.8, col = "#111111"),
      legend_height = unit(16, "mm"),
      grid_width = unit(2.8, "mm")
    )
  )
  draw(ht, heatmap_legend_side = "right", padding = unit(c(2, 2, 2, 2), "mm"))
  grid.text(paste0("Total number of\ninteractions ", TIMES_SIGN, "10", SUP_3),
            x = unit(0.92, "npc"), y = unit(0.92, "npc"),
            gp = gpar(fontsize = 7.2, col = "#111111"))
}

save_panel_outputs(draw_fn = draw_4i, fig_id = "fig04", panel_id = "I", width_in = 6.86, height_in = 3.16)
cat("[DONE] fig04_I\n")
