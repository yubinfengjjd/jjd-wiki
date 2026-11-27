#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 1 Panel G (Atomic Panel Script · Iron Law 6 0.00pt Center)
# Native Package: ComplexHeatmap::Heatmap (L2) — Owner e371+e422 Ro/e + scDist
# Physical Size : 3.55 x 4.80 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig02", "fig02_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

roe_df <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_roe.tsv"), data.table = FALSE)
scd_df <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_scdist_summary.tsv"), data.table = FALSE)
stopifnot(nrow(roe_df) >= 24, nrow(scd_df) >= 8, all(is.finite(roe_df$roe)))

row_ord  <- c("Endo", "Fib", "Myeloid", "Throcytes", "Plasma", "B cell", "NK cell", "T cell")
col_ord  <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
col_disp <- w2_fmt_tissue(col_ord)

mat_roe <- matrix(NA_real_, nrow = length(row_ord), ncol = length(col_ord), dimnames = list(row_ord, col_disp))
mat_sym <- matrix("", nrow = length(row_ord), ncol = length(col_ord), dimnames = list(row_ord, col_disp))
for (i in seq_len(nrow(roe_df))) {
  r <- roe_df$celltype[i]
  c_idx <- match(roe_df$tissue_group[i], col_ord)
  if (r %in% row_ord && !is.na(c_idx)) {
    mat_roe[r, c_idx] <- roe_df$roe[i]
    mat_sym[r, c_idx] <- roe_df$roe_symbol[i]
  }
}
assert_matrix_nonconstant(mat_roe, "Fig1G Ro/e")
max_roe <- max(mat_roe, na.rm = TRUE)

scd_prim <- scd_df %>%
  dplyr::filter(is_primary == TRUE | is_primary == "TRUE") %>%
  dplyr::slice(match(row_ord, celltype))
stopifnot(nrow(scd_prim) == length(row_ord), all(is.finite(scd_prim$dist)))
xmax_d <- max(12.0, max(scd_prim$ci_high, na.rm = TRUE) * 1.15)

col_fun <- circlize::colorRamp2(
  c(0.0, 0.35, 0.70, 1.00, 1.40, 1.85, 2.35, max(2.89, max_roe)),
  c("#26355C", "#42709B", "#89B7D6", "#D9E8F2", "#F4DCD9", "#D1695D", "#9B2F32", "#631722")
)

row_ticks_anno <- ComplexHeatmap::rowAnnotation(
  rticks = ComplexHeatmap::anno_empty(border = FALSE, width = grid::unit(2.2, "mm")),
  show_annotation_name = FALSE
)
dist_anno <- ComplexHeatmap::rowAnnotation(
  dist_forest = ComplexHeatmap::anno_empty(border = TRUE, width = grid::unit(27, "mm")),
  show_annotation_name = FALSE
)
bot_ticks_anno <- ComplexHeatmap::HeatmapAnnotation(
  bticks = ComplexHeatmap::anno_empty(border = FALSE, height = grid::unit(2.2, "mm")),
  show_annotation_name = FALSE
)

ht_1g <- ComplexHeatmap::Heatmap(
  mat_roe,
  name = "roe_1g",
  col = col_fun,
  width  = grid::unit(34, "mm"),
  height = grid::unit(76, "mm"),
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  rect_gp = grid::gpar(col = TOKEN_INNER_GRID, lwd = TOKEN_LWD_INNER),
  border = TOKEN_BORDER_BLACK,
  border_gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_OUTER),
  left_annotation = row_ticks_anno,
  right_annotation = dist_anno,
  bottom_annotation = bot_ticks_anno,
  row_names_side = "left",
  row_names_gp = grid::gpar(fontsize = 8.4, col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY),
  column_names_side = "bottom",
  column_names_rot = 45,
  column_names_gp = grid::gpar(fontsize = 8.0, col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY),
  cell_fun = function(j, i, x, y, width, height, fill) {
    v <- mat_roe[i, j]
    txt_col <- if (v >= 2.20 || v <= 0.22) "#F5F5F5" else TOKEN_INK_PRIMARY
    grid::grid.text(mat_sym[i, j], x = x, y = y,
                    gp = grid::gpar(fontsize = 9.8, fontface = "bold", col = txt_col, fontfamily = TOKEN_FONT_FAMILY))
  },
  show_heatmap_legend = FALSE
)

# Standalone titleless colorbar anchored at exact x = 0.5 npc of roe_1g (0.00 pt center error!)
bar_w_mm <- 28.0
bar_h_mm <- 3.6
lgd_1g <- ComplexHeatmap::Legend(
  col_fun      = col_fun,
  title        = NULL,
  direction    = "horizontal",
  at           = c(0.5, 1.0, 1.5, 2.0, 2.5, round(max_roe, 1)),
  labels       = c("0.5", "1", "1.5", "2", "2.5", sprintf("%.1f", max_roe)),
  labels_gp    = grid::gpar(fontsize = 6.2, col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY),
  legend_width = grid::unit(bar_w_mm, "mm"),
  grid_height  = grid::unit(bar_h_mm, "mm"),
  border       = TOKEN_BORDER_BLACK,
  tick_length  = grid::unit(1.0, "mm")
)

draw_fig01_G <- function() {
  ComplexHeatmap::draw(
    ht_1g,
    padding = grid::unit(c(4, 2, 13.0, 2), "mm")
  )
  nr <- nrow(mat_roe); nc <- ncol(mat_roe)
  ComplexHeatmap::decorate_heatmap_body("roe_1g", {
    grid::grid.rect(gp = grid::gpar(fill = NA, col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_OUTER))
    grid::pushViewport(grid::viewport(clip = "off"))
    bar_bot_y <- grid::unit(1, "npc") + grid::unit(3.6, "mm")
    ComplexHeatmap::draw(
      lgd_1g,
      x    = grid::unit(0.5, "npc"),
      y    = bar_bot_y,
      just = c("center", "bottom")
    )
    grid::grid.text(
      "Ro/e",
      x    = grid::unit(0.5, "npc") - grid::unit(bar_w_mm / 2 + 2.0, "mm"),
      y    = bar_bot_y + grid::unit(2.8 + bar_h_mm / 2, "mm"),
      just = c("right", "center"),
      gp   = grid::gpar(fontsize = 8.4, fontface = "bold", col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY)
    )
    grid::popViewport()
  })
  ComplexHeatmap::decorate_annotation("rticks", {
    for (i in seq_len(nr)) {
      yy <- (nr - i + 0.5) / nr
      grid::grid.segments(x0 = grid::unit(0.15, "npc"), x1 = grid::unit(1, "npc"), y0 = yy, y1 = yy,
                          gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_TICK))
    }
  })
  ComplexHeatmap::decorate_annotation("bticks", {
    for (j in seq_len(nc)) {
      xx <- (j - 0.5) / nc
      grid::grid.segments(x0 = xx, x1 = xx, y0 = grid::unit(1, "npc"), y1 = grid::unit(0.15, "npc"),
                          gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_TICK))
    }
  })
  ComplexHeatmap::decorate_annotation("dist_forest", {
    grid::grid.rect(gp = grid::gpar(fill = "white", col = TOKEN_BORDER_BLACK, lwd = 1.2))
    ticks_x <- c(0, 3, 6, 9, 12)
    ticks_x <- ticks_x[ticks_x <= xmax_d]
    for (tx in ticks_x) {
      ux <- (tx / xmax_d) * 0.88 + 0.06
      grid::grid.segments(x0 = ux, x1 = ux, y0 = 0, y1 = 1, gp = grid::gpar(col = "#EAECEF", lwd = 0.5))
      grid::grid.segments(x0 = ux, x1 = ux, y0 = grid::unit(0, "npc"), y1 = grid::unit(-1.6, "mm"),
                          gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = 1.1))
      grid::grid.text(as.character(tx), x = ux, y = grid::unit(-3.4, "mm"),
                      gp = grid::gpar(fontsize = 6.2, col = TOKEN_INK_PRIMARY))
    }
    grid::grid.text("Dist.", x = 0.5, y = grid::unit(-7.2, "mm"),
                    gp = grid::gpar(fontsize = 7.6, fontface = "bold", col = TOKEN_INK_PRIMARY))
    for (i in seq_len(nr)) {
      yy <- (nr - i + 0.5) / nr
      ct_col <- unname(W2_PAL_FIG1_CT8[row_ord[i]])
      x_pt <- (scd_prim$dist[i] / xmax_d) * 0.88 + 0.06
      x_lo <- (scd_prim$ci_low[i] / xmax_d) * 0.88 + 0.06
      x_hi <- (scd_prim$ci_high[i] / xmax_d) * 0.88 + 0.06
      grid::grid.segments(x0 = x_lo, x1 = x_hi, y0 = yy, y1 = yy, gp = grid::gpar(col = ct_col, lwd = 1.35))
      grid::grid.points(x = grid::unit(x_pt, "npc"), y = grid::unit(yy, "npc"), pch = 21,
                        size = grid::unit(2.6, "mm"),
                        gp = grid::gpar(fill = ct_col, col = TOKEN_BORDER_BLACK, lwd = 0.75))
      lbl <- sprintf("%.1f (%.1f-%.1f)", scd_prim$dist[i], scd_prim$ci_low[i], scd_prim$ci_high[i])
      grid::grid.text(lbl, x = 0.07, y = yy + 0.036, just = c("left", "bottom"),
                      gp = grid::gpar(fontsize = 5.1, col = "#222222"))
    }
  })
}

export_panel_draw(draw_fig01_G, "fig01", "G", width_in = 3.55, height_in = 4.80, dpi = 300L)
rm(list = ls()); gc()
