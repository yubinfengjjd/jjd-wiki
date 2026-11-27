#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel I (Atomic Panel Script · Iron Law 6 0.00pt Center)
# Native Package: ComplexHeatmap::Heatmap (L2) — Owner e371+e422 Gold Standard Ro/e
# Physical Size : 3.15 x 3.85 in (exact 1:1 vector PDF + 300-DPI PNG)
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

epi_roe <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_epi_roe.tsv"), data.table = FALSE)
roe_sub <- epi_roe %>% dplyr::filter(group_level == "epi_subtype")
stopifnot(nrow(roe_sub) >= 18, all(is.finite(roe_sub$roe)))

row_ord  <- c("FN1+ Malig", "C3+ Malig", "TM4SF1+ Malig", "APOE+ Malig", "nTFCs", "IGSF1+ Malig")
col_ord  <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
col_disp <- w2_fmt_tissue(col_ord)

mat_roe <- matrix(NA_real_, nrow = length(row_ord), ncol = length(col_ord), dimnames = list(row_ord, col_disp))
mat_sym <- matrix("", nrow = length(row_ord), ncol = length(col_ord), dimnames = list(row_ord, col_disp))
for (i in seq_len(nrow(roe_sub))) {
  r <- roe_sub$group[i]
  c_idx <- match(roe_sub$tissue_group[i], col_ord)
  if (r %in% row_ord && !is.na(c_idx)) {
    mat_roe[r, c_idx] <- roe_sub$roe[i]
    mat_sym[r, c_idx] <- roe_sub$roe_class[i]
  }
}
assert_matrix_nonconstant(mat_roe, "Fig2I Ro/e")
max_roe <- max(mat_roe, na.rm = TRUE)

col_fun <- circlize::colorRamp2(
  c(0.0, 0.35, 0.75, 1.15, 1.55, max(1.90, max_roe)),
  c("#F4F9FC", "#C9E3F1", "#8ABCE0", "#5B8EC2", "#3B5E9E", "#243970")
)

row_expr <- make_subtype_expr(row_ord, bold_target = "TM4SF1+ Malig")
row_cols <- ifelse(row_ord == "TM4SF1+ Malig", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)

row_ticks_anno <- ComplexHeatmap::rowAnnotation(
  rticks = ComplexHeatmap::anno_empty(border = FALSE, width = grid::unit(2.2, "mm")),
  show_annotation_name = FALSE
)
bot_ticks_anno <- ComplexHeatmap::HeatmapAnnotation(
  bticks = ComplexHeatmap::anno_empty(border = FALSE, height = grid::unit(2.2, "mm")),
  show_annotation_name = FALSE
)

ht_2i <- ComplexHeatmap::Heatmap(
  mat_roe,
  name = "roe_2i",
  col = col_fun,
  width  = grid::unit(34, "mm"),
  height = grid::unit(54, "mm"),
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  rect_gp = grid::gpar(col = TOKEN_INNER_GRID, lwd = TOKEN_LWD_INNER),
  border = TOKEN_BORDER_BLACK,
  border_gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_OUTER),
  left_annotation = row_ticks_anno,
  bottom_annotation = bot_ticks_anno,
  row_labels = row_expr,
  row_names_side = "left",
  row_names_gp = grid::gpar(fontsize = 8.4, col = row_cols, fontfamily = TOKEN_FONT_FAMILY),
  column_names_side = "bottom",
  column_names_rot = 45,
  column_names_gp = grid::gpar(fontsize = 8.0, col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY),
  cell_fun = function(j, i, x, y, width, height, fill) {
    v <- mat_roe[i, j]
    txt_col <- if (v >= 1.45) "#F5F5F5" else TOKEN_INK_PRIMARY
    grid::grid.text(mat_sym[i, j], x = x, y = y,
                    gp = grid::gpar(fontsize = 10.2, fontface = "bold", col = txt_col, fontfamily = TOKEN_FONT_FAMILY))
  },
  show_heatmap_legend = FALSE
)

# Standalone titleless colorbar anchored at exact x = 0.5 npc of roe_2i (0.00 pt center error!)
bar_w_mm <- 28.0
bar_h_mm <- 3.6
at_vals  <- unique(c(0, 0.5, 1.0, 1.5, round(max_roe, 1)))
lgd_2i <- ComplexHeatmap::Legend(
  col_fun      = col_fun,
  title        = NULL,
  direction    = "horizontal",
  at           = at_vals,
  labels       = as.character(at_vals),
  labels_gp    = grid::gpar(fontsize = 6.4, col = TOKEN_INK_PRIMARY, fontfamily = TOKEN_FONT_FAMILY),
  legend_width = grid::unit(bar_w_mm, "mm"),
  grid_height  = grid::unit(bar_h_mm, "mm"),
  border       = TOKEN_BORDER_BLACK,
  tick_length  = grid::unit(1.0, "mm")
)

draw_fig02_I <- function() {
  ComplexHeatmap::draw(
    ht_2i,
    padding = grid::unit(c(4, 2, 13.0, 2), "mm")
  )
  nr <- nrow(mat_roe); nc <- ncol(mat_roe)
  ComplexHeatmap::decorate_heatmap_body("roe_2i", {
    grid::grid.rect(gp = grid::gpar(fill = NA, col = TOKEN_BORDER_BLACK, lwd = TOKEN_LWD_OUTER))
    grid::pushViewport(grid::viewport(clip = "off"))
    bar_bot_y <- grid::unit(1, "npc") + grid::unit(3.6, "mm")
    ComplexHeatmap::draw(
      lgd_2i,
      x    = grid::unit(0.5, "npc"),
      y    = bar_bot_y,
      just = c("center", "bottom")
    )
    grid::grid.text(
      "R o/e",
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
}

export_panel_draw(draw_fig02_I, "fig02", "I", width_in = 3.15, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
