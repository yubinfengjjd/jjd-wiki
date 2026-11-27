#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel C (Atomic Panel Script)
# Native Package: ComplexHeatmap + circlize (Diagonal Cluster Highlight Frames)
# Physical Size : 4.45 x 4.65 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(dplyr)
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

cor_raw <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_subtype_corr.tsv"), data.table = FALSE)
stopifnot(nrow(cor_raw) > 50, all(is.finite(cor_raw$spearman_r)))

cor_sub <- cor_raw %>%
  dplyr::group_by(subtype_a, subtype_b) %>%
  dplyr::summarise(r = mean(spearman_r, na.rm = TRUE), .groups = "drop")

subs <- sort(unique(cor_sub$subtype_a))
n_s <- length(subs)
mat_r <- matrix(NA_real_, nrow = n_s, ncol = n_s, dimnames = list(subs, subs))
for (i in seq_len(nrow(cor_sub))) {
  mat_r[cor_sub$subtype_a[i], cor_sub$subtype_b[i]] <- cor_sub$r[i]
}
mat_r <- (mat_r + t(mat_r)) / 2
diag(mat_r) <- 1.0
assert_matrix_nonconstant(mat_r, "Fig3C corr")

# Hierarchical clustering order + contiguous 3-module partition for diagonal black frames
dist_mat <- matrix(pmax(0, 1 - as.numeric(mat_r)), nrow = nrow(mat_r), ncol = ncol(mat_r), dimnames = dimnames(mat_r))
hc <- stats::hclust(stats::as.dist(dist_mat), method = "ward.D2")
ord_names <- rownames(mat_r)[hc$order]
mat_r <- mat_r[ord_names, ord_names]
cl3 <- stats::cutree(hc, k = 3)[ord_names]
rle_cl <- rle(as.integer(cl3))

# Vivid diverging blue-cream-red palette matching original Fig 3C
r_min <- min(mat_r, na.rm = TRUE)
lo_val <- floor(r_min * 10) / 10
mid_val <- stats::median(mat_r[upper.tri(mat_r)], na.rm = TRUE)
col_fun <- circlize::colorRamp2(
  c(lo_val, lo_val + (mid_val - lo_val) * 0.5, mid_val, mid_val + (1 - mid_val) * 0.55, 1.0),
  c("#2B5B8F", "#87B6D6", "#F7F3EA", "#E67B5A", "#B2182B")
)

lbl_expr <- make_subtype_expr(ord_names, bold_target = "SPP1+ TAM")
lbl_cols <- ifelse(ord_names == "SPP1+ TAM", TOKEN_CRIMSON_HI, TOKEN_INK_PRIMARY)

# Off-diagonal high-correlation stars (top quartile, r >= 0.85)
r_thr <- stats::quantile(mat_r[upper.tri(mat_r)], 0.78, na.rm = TRUE)

ht_3c <- ComplexHeatmap::Heatmap(
  mat_r,
  name = "corr_hm",
  col = col_fun,
  width  = grid::unit(64, "mm"),
  height = grid::unit(64, "mm"),
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  rect_gp = grid::gpar(col = "#D0D4D9", lwd = 0.75),
  border = TOKEN_BORDER_BLACK,
  border_gp = grid::gpar(col = TOKEN_BORDER_BLACK, lwd = 1.4),
  row_labels = lbl_expr,
  column_labels = lbl_expr,
  row_names_side = "left",
  column_names_side = "top",
  column_names_rot = 45,
  row_names_gp = grid::gpar(fontsize = 8.4, col = lbl_cols, fontfamily = TOKEN_FONT_FAMILY),
  column_names_gp = grid::gpar(fontsize = 8.2, col = lbl_cols, fontfamily = TOKEN_FONT_FAMILY),
  cell_fun = function(j, i, x, y, width, height, fill) {
    v <- mat_r[i, j]
    if (i != j && v >= r_thr) {
      grid::grid.text("*", x = x, y = y - grid::unit(0.15, "mm"),
                      gp = grid::gpar(fontsize = 12.0, fontface = "bold", col = TOKEN_INK_PRIMARY))
    }
  },
  heatmap_legend_param = list(
    title = "r",
    title_gp = grid::gpar(fontsize = 9.0, fontface = "bold.italic", col = TOKEN_INK_PRIMARY),
    labels_gp = grid::gpar(fontsize = 7.4, col = TOKEN_INK_PRIMARY),
    legend_height = grid::unit(4.4, "cm"),
    grid_width = grid::unit(3.6, "mm"),
    border = TOKEN_BORDER_BLACK
  )
)

draw_fig03_C <- function() {
  ComplexHeatmap::draw(
    ht_3c,
    heatmap_legend_side = "right",
    padding             = grid::unit(c(4, 3, 3, 3), "mm")
  )
  # Draw crisp thick black diagonal cluster highlight boxes (matching original Fig 3C!)
  ComplexHeatmap::decorate_heatmap_body("corr_hm", {
    n <- nrow(mat_r)
    pos <- 0L
    for (len in rle_cl$lengths) {
      i1 <- pos + 1L
      i2 <- pos + len
      if (len >= 2L) {
        x0 <- (i1 - 1) / n; x1 <- i2 / n
        y1 <- 1 - (i1 - 1) / n; y0 <- 1 - i2 / n
        grid::grid.rect(
          x = (x0 + x1) / 2, y = (y0 + y1) / 2,
          width = x1 - x0, height = y1 - y0,
          gp = grid::gpar(fill = NA, col = TOKEN_BORDER_BLACK, lwd = 2.0)
        )
      }
      pos <- i2
    }
  })
}

export_panel_draw(draw_fig03_C, "fig03", "C", width_in = 4.45, height_in = 4.65, dpi = 300L)
rm(list = ls()); gc()
