#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 7 Panel B (Iron Law 7 Pure Canvas · Round 2/2 10.2pt Row Names)
# Native Package: ComplexHeatmap::Heatmap + circlize::colorRamp2
#                 111 ML Combos x 4 Columns starting directly at top Cohort strip
#                 Enlarged 10.2pt bold row names (~15-16px ink height matching ORIG 16px)
#                 + Right Mean AUC + Bottom Centered 'AUC' Colorbar (<=0.5pt)
# Physical Size : 5.55 x 20.05 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
  library(data.table)
})

m111_df <- data.table::fread(file.path(DATA_DIR, "fig07", "fig07_111_models_auc.tsv"), data.table = FALSE)
stopifnot(nrow(m111_df) == 111L)

m111_ord <- m111_df[order(-m111_df$auc_mean_train_test_meta_batch), , drop = FALSE]

mat <- as.matrix(m111_ord[, c("auc_train", "auc_tcga_test",
                              "auc_meta_batch_combat_unlabeled",
                              "auc_meta_frozen_single_sample")])
rownames(mat) <- m111_ord$model
colnames(mat) <- c("Train", "Test", "Meta(B)", "Meta(F)")
assert_matrix_nonconstant(mat, "fig07_B_auc_111x4")

mean_auc <- as.numeric(m111_ord$auc_mean_train_test_meta_batch)
stopifnot(length(mean_auc) == 111L, all(is.finite(mean_auc)))

# Untruncated 6-stop 0.50-anchored ramp honestly preserving Meta(F) < 0.50 deep navy cells
col_fun <- circlize::colorRamp2(
  c(0.25, 0.45, 0.50, 0.65, 0.78, 0.98),
  c("#1D4E89", "#6BAED6", "#D9E6F2", "#E8B98A", "#C44E3A", "#8B1A1A")
)

top_ha <- ComplexHeatmap::HeatmapAnnotation(
  Cohort = factor(colnames(mat), levels = colnames(mat)),
  col    = list(Cohort = W3B_PAL_COH4),
  show_annotation_name = FALSE,
  show_legend          = FALSE,
  simple_anno_size     = grid::unit(3.8, "mm"),
  gp                   = grid::gpar(col = "white", lwd = 0.85)
)

right_ha <- ComplexHeatmap::rowAnnotation(
  mean_bar = ComplexHeatmap::anno_barplot(
    mean_auc,
    baseline   = 0,
    ylim       = c(0, 0.90),
    bar_width  = 0.80,
    border     = FALSE,
    gp         = grid::gpar(fill = "#4682B4", col = NA),
    axis       = TRUE,
    axis_param = list(
      side = "bottom",
      at = c(0, 0.4, 0.8),
      labels = c("0", "0.4", "0.8"),
      gp = grid::gpar(fontsize = 7.2, col = "#111111")
    )
  ),
  width = grid::unit(20.5, "mm"),
  show_annotation_name = FALSE,
  gap = grid::unit(1.4, "mm")
)

ht <- ComplexHeatmap::Heatmap(
  mat,
  name                = "auc_hm",
  col                 = col_fun,
  cluster_rows        = FALSE,
  cluster_columns     = FALSE,
  show_row_names      = TRUE,
  row_names_side      = "left",
  row_names_gp        = grid::gpar(fontsize = 10.2, fontface = "bold", col = "#111111"),
  row_names_max_width = grid::unit(73.5, "mm"),
  show_column_names   = TRUE,
  column_names_side   = "top",
  column_names_rot    = 0,
  column_names_centered = TRUE,
  column_names_gp     = grid::gpar(fontsize = 7.0, fontface = "bold", col = "#111111"),
  top_annotation      = top_ha,
  right_annotation    = right_ha,
  width               = grid::unit(40.5, "mm"),
  rect_gp             = grid::gpar(col = "white", lwd = 0.55),
  border              = "#111111",
  border_gp           = grid::gpar(col = "#111111", lwd = 0.80),
  show_heatmap_legend = FALSE,
  cell_fun = function(j, i, x, y, width, height, fill) {
    v <- mat[i, j]
    txt_col <- if (v < 0.44 || v >= 0.86) "#FFFFFF" else "#111111"
    grid::grid.text(sprintf("%.3f", v), x = x, y = y,
                    gp = grid::gpar(fontsize = 6.3, fontface = "plain", col = txt_col))
  }
)

# Title-free horizontal AUC colorbar centered STRICTLY on auc_hm viewport (<=0.5pt precision!)
lgd_auc <- ComplexHeatmap::Legend(
  title        = NULL,
  col_fun      = col_fun,
  direction    = "horizontal",
  at           = c(0.25, 0.50, 0.75, 1.00),
  labels       = c("0.25", "0.50", "0.75", "1.00"),
  legend_width = grid::unit(30.0, "mm"),
  grid_height  = grid::unit(3.2, "mm"),
  border       = "#111111",
  labels_gp    = grid::gpar(fontsize = 7.0, col = "#111111")
)

draw_fig07_B <- function() {
  grid::grid.newpage()
  # Start directly from top Cohort strip (4.5 mm top pad -> zero redundant/grey titles!)
  ComplexHeatmap::draw(
    ht,
    padding = grid::unit(c(19.0, 1.8, 4.5, 2.0), "mm"),
    newpage = FALSE
  )

  # Crisp white 3-decimal Mean AUC labels inside right end of each steel-blue bar
  ComplexHeatmap::decorate_annotation("mean_bar", {
    n_r <- length(mean_auc)
    y_pos <- (n_r - seq_len(n_r) + 0.5) / n_r
    for (i in seq_len(n_r)) {
      grid::grid.text(
        sprintf("%.3f", mean_auc[i]),
        x = grid::unit(mean_auc[i] - 0.025, "native"),
        y = grid::unit(y_pos[i], "npc"),
        just = c("right", "centre"),
        gp = grid::gpar(fontsize = 6.0, fontface = "bold", col = "#FFFFFF")
      )
    }
    grid::grid.text(
      "Mean AUC",
      x = grid::unit(0.5, "npc"), y = grid::unit(1, "npc") + grid::unit(4.4, "mm"),
      just = c("centre", "bottom"),
      gp = grid::gpar(fontsize = 7.8, fontface = "bold", col = "#111111")
    )
  })

  # Center colorbar body at EXACT x = unit(0.5, "npc") of auc_hm viewport (0.000 pt offset!)
  ComplexHeatmap::decorate_heatmap_body("auc_hm", {
    grid::grid.text(
      "AUC",
      x = grid::unit(0.5, "npc") - grid::unit(17.0, "mm"),
      y = grid::unit(-7.8, "mm"),
      just = c("right", "centre"),
      gp = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111")
    )
    grid::pushViewport(grid::viewport(
      x = grid::unit(0.5, "npc"), y = grid::unit(-8.5, "mm"),
      just = c("centre", "centre")
    ))
    ComplexHeatmap::draw(lgd_auc)
    grid::popViewport()

    # Compact pure-black 4-cohort horizontal legend cleanly below colorbar (zero right clipping!)
    coh_lbls <- c("Train", "Test", "Meta(B)", "Meta(F)")
    coh_cols <- unname(W3B_PAL_COH4[coh_lbls])
    x_starts <- c(-11.0, 3.0, 16.0, 32.5)
    y_coh    <- -15.6
    grid::grid.text("Cohort", x = grid::unit(-13.5, "mm"), y = grid::unit(y_coh, "mm"),
                    just = c("right", "centre"), gp = grid::gpar(fontsize = 7.5, fontface = "bold", col = "#111111"))
    for (k in seq_along(coh_lbls)) {
      grid::grid.rect(x = grid::unit(x_starts[k], "mm"), y = grid::unit(y_coh, "mm"),
                      width = grid::unit(3.0, "mm"), height = grid::unit(3.0, "mm"),
                      just = c("left", "centre"),
                      gp = grid::gpar(fill = coh_cols[k], col = "#111111", lwd = 0.45))
      grid::grid.text(coh_lbls[k], x = grid::unit(x_starts[k] + 3.8, "mm"), y = grid::unit(y_coh, "mm"),
                      just = c("left", "centre"), gp = grid::gpar(fontsize = 7.0, col = "#111111"))
    }
  })
}

export_panel_draw(draw_fig07_B, "fig07", "B", width_in = 5.55, height_in = 20.05, dpi = 300L)
rm(list = ls()); gc()
