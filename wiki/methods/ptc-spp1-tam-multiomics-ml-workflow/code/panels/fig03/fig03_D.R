#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel D (Atomic Panel Script · Round 2/2 1:1 Micro-Craft)
# Native Package: ComplexHeatmap + circlize (Midpoint-Anchored Uncapped Ro/e)
# Physical Size : 2.95 x 4.65 in (1:1 exact vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(data.table)
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

# 1. Load frozen T2 Ro/e table & enforce data assertions
roe_raw <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_myeloid_roe.tsv"), data.table = FALSE)
roe_sub <- roe_raw[roe_raw$group_level == "mye_subtype", , drop = FALSE]
stopifnot(nrow(roe_sub) == 33, all(is.finite(roe_sub$roe)))

row_order <- c(
  "SPP1+ TAM", "unassigned", "Neut", "mDC", "Cycling Mye",
  "cDC2", "cDC1", "CD16+ mono", "CD14+ mono", "C1Q+ TAM", "APOC1+ TAM"
)
col_order <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
stopifnot(setequal(unique(roe_sub$group), row_order), setequal(unique(roe_sub$tissue_group), col_order))

mat_val <- matrix(NA_real_, nrow = length(row_order), ncol = length(col_order),
                  dimnames = list(row_order, col_order))
mat_sym <- matrix("", nrow = length(row_order), ncol = length(col_order),
                  dimnames = list(row_order, col_order))
for (i in seq_len(nrow(roe_sub))) {
  r <- roe_sub$group[i]
  c_nm <- roe_sub$tissue_group[i]
  mat_val[r, c_nm] <- roe_sub$roe[i]
  mat_sym[r, c_nm] <- roe_sub$roe_class[i]
}
assert_matrix_nonconstant(mat_val, "Fig3D Ro/e")

# 2. Uncapped midpoint-anchored (Ro/e = 1.0) circlize::colorRamp2 matching orig Fig 3D
obs_max <- max(mat_val, na.rm = TRUE)
stops_val <- TOKEN_ROE_STOPS_VAL
stops_val[length(stops_val)] <- max(stops_val[length(stops_val)], ceiling(obs_max * 100) / 100)
col_fun <- circlize::colorRamp2(stops_val, TOKEN_ROE_STOPS_HEX)

# 3. True superscript '+' via plotmath expressions (1:1 tight italic typography)
row_expr <- expression(
  bolditalic(SPP1^"+" * TAM),
  italic(unassigned),
  italic(Neut),
  italic(mDC),
  italic(Cycling ~ Mye),
  italic(cDC2),
  italic(cDC1),
  italic(CD16^"+" * mono),
  italic(CD14^"+" * mono),
  italic(C1Q^"+" * TAM),
  italic(APOC1^"+" * TAM)
)
row_cols <- ifelse(row_order == "SPP1+ TAM", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)
col_disp <- c("ANT", paste0("Tumor(LN", intToUtf8(0x2212L), ")"), "Tumor(LN+)")
colnames(mat_val) <- col_disp
colnames(mat_sym) <- col_disp

# 4. Native ComplexHeatmap: bold outer black frame, fine charcoal inner grid, both-axis ticks
ha_left_gap <- ComplexHeatmap::rowAnnotation(
  tk_l = ComplexHeatmap::anno_empty(border = FALSE, width = grid::unit(2.6, "mm")),
  show_annotation_name = FALSE
)
ha_bot_gap <- ComplexHeatmap::HeatmapAnnotation(
  tk_b = ComplexHeatmap::anno_empty(border = FALSE, height = grid::unit(2.2, "mm")),
  show_annotation_name = FALSE
)

ht_3d <- ComplexHeatmap::Heatmap(
  mat_val,
  name = "roe_hm",
  col = col_fun,
  width  = grid::unit(42.5, "mm"),
  height = grid::unit(80.5, "mm"),
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  left_annotation   = ha_left_gap,
  bottom_annotation = ha_bot_gap,
  rect_gp   = grid::gpar(col = TOKEN_INNER_GRID, lwd = TOKEN_LWD_INNER),
  border    = TOKEN_BORDER_BLACK,
  border_gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_OUTER),
  row_labels = row_expr,
  row_names_side = "left",
  row_names_gp = grid::gpar(fontsize = 10.2, col = row_cols, fontfamily = TOKEN_FONT_FAMILY),
  row_names_max_width = grid::unit(2.9, "cm"),
  column_names_side = "bottom",
  column_names_rot = 45,
  column_names_gp = grid::gpar(fontsize = 10.2, col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY),
  column_names_max_height = grid::unit(2.2, "cm"),
  cell_fun = function(j, i, x, y, width, height, fill) {
    v <- mat_val[i, j]
    txt_col <- if (v <= 0.35 || v >= 2.60) "#F5F5F5" else TOKEN_INK_PRIMARY
    grid::grid.text(
      mat_sym[i, j], x = x, y = y,
      gp = grid::gpar(fontsize = 10.8, fontface = "plain", col = txt_col, fontfamily = TOKEN_FONT_FAMILY)
    )
  },
  show_heatmap_legend = FALSE
)

# Standalone titleless colorbar drawn at exact x = 0.5 npc of roe_hm (0.00 pt center error!)
bar_w_mm <- 31.5
bar_h_mm <- 4.6
lgd_3d <- ComplexHeatmap::Legend(
  col_fun      = col_fun,
  title        = NULL,
  direction    = "horizontal",
  at           = c(0, 0.5, 1.0, 1.5, 2.0, 2.5, stops_val[length(stops_val)]),
  labels       = c("0", "0.5", "1.0", "1.5", "2.0", "2.5", sprintf("%.1f", obs_max)),
  labels_gp    = grid::gpar(fontsize = 7.4, col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY),
  legend_width = grid::unit(bar_w_mm, "mm"),
  grid_height  = grid::unit(bar_h_mm, "mm"),
  border       = TOKEN_BORDER_BLACK,
  tick_length  = grid::unit(1.3, "mm")
)

draw_fig03_D <- function() {
  ComplexHeatmap::draw(
    ht_3d,
    padding = grid::unit(c(5.0, 1.5, 12.0, 2.0), "mm")
  )
  # Crisp bold black outer frame + left 11 ticks + bottom 3 ticks + dead-center top colorbar
  ComplexHeatmap::decorate_heatmap_body("roe_hm", {
    grid::grid.rect(gp = grid::gpar(fill = NA, col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_OUTER))
    nr <- nrow(mat_val)
    ys <- (seq_len(nr) - 0.5) / nr
    for (yk in ys) {
      grid::grid.lines(
        x = grid::unit(c(-1.8, 0), "mm"),
        y = grid::unit(c(yk, yk), "npc"),
        gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_TICK)
      )
    }
    nc <- ncol(mat_val)
    xs <- (seq_len(nc) - 0.5) / nc
    for (xk in xs) {
      grid::grid.lines(
        x = grid::unit(c(xk, xk), "npc"),
        y = grid::unit(c(-1.6, 0), "mm"),
        gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_TICK)
      )
    }
    # Push non-clipping viewport anchored directly to roe_hm so x = 0.5 npc is exact heatmap center
    grid::pushViewport(grid::viewport(clip = "off"))
    bar_bot_y <- grid::unit(1, "npc") + grid::unit(3.6, "mm")
    ComplexHeatmap::draw(
      lgd_3d,
      x    = grid::unit(0.5, "npc"),
      y    = bar_bot_y,
      just = c("center", "bottom")
    )
    grid::grid.text(
      "R o/e",
      x    = grid::unit(0.5, "npc") - grid::unit(bar_w_mm / 2 + 2.2, "mm"),
      y    = bar_bot_y + grid::unit(3.2 + bar_h_mm / 2, "mm"),
      just = c("right", "center"),
      gp   = grid::gpar(fontsize = 11.4, fontface = "plain", col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY)
    )
    grid::popViewport()
  })
}

export_panel_draw(draw_fig03_D, "fig03", "D", width_in = 2.95, height_in = 4.65, dpi = 300L)
rm(list = ls()); gc()
