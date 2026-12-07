# src/panels/fig09/fig09_A.R — Native ComplexHeatmap 77-ML C-index matrix + right external-mean barplot
# Consumes Track A (primary_leakage_free) 77 models across GSE14520, TCGA-LIHC, LIRI-JP;
# highlights CV5-selected primary model GBM with dashed crimson box; locked cell aspect 2.796 vs 400-DPI orig 2.795.
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave4.R"))

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig09_77ml_cindex_matrix.tsv"), check.names = FALSE)
trA <- df[df$track == "primary_leakage_free", , drop = FALSE]
trA <- trA[order(-trA$mean_ext_cindex, trA$combo_name), , drop = FALSE]

mat <- as.matrix(trA[, c("cindex_GSE14520", "cindex_TCGA_LIHC", "cindex_LIRI_JP")])
colnames(mat) <- c("GSE14520", "TCGA-LIHC", "LIRI-JP")
rn <- trA$combo_name
gbm_idx <- which(rn == "GBM")[1]
rn[gbm_idx] <- "GBM (Track A CV5)"
rownames(mat) <- rn

mean_ext <- trA$mean_ext_cindex

# Unclipped C-index ramp [0.50, 0.95] covering all 77x3 Track A cells (min 0.565, max 0.922 -> zero saturation)
col_fun <- circlize::colorRamp2(c(0.50, 0.58, 0.68, 0.80, 0.95), PAL_9A_CINDEX)

top_ha <- HeatmapAnnotation(
  Cohort = factor(colnames(mat), levels = colnames(mat)),
  col = list(Cohort = PAL_9A_COHORT),
  show_annotation_name = FALSE,
  show_legend = FALSE,
  simple_anno_size = unit(2.6, "mm")
)

right_ha <- rowAnnotation(
  MeanExt = anno_barplot(
    mean_ext,
    gp = gpar(fill = "#4A89BD", col = "white", lwd = 0.35),
    ylim = c(0, 0.72),
    border = FALSE,
    bar_width = 0.90,
    axis_param = list(
      side = "bottom",
      at = c(0, 0.2, 0.4, 0.6),
      labels = c("0", "0.2", "0.4", "0.6"),
      gp = gpar(fontsize = 5.4, col = INK_BLACK)
    ),
    width = unit(18.5, "mm")
  ),
  show_annotation_name = FALSE
)

# Locked cell dimensions matching real 400-DPI original Fig 9A cell aspect 2.795 (9.10 / 3.26 = 2.791)
cw <- unit(9.10, "mm")
ch <- unit(3.26, "mm")

row_fontface <- ifelse(seq_len(nrow(mat)) == gbm_idx, "bold", "plain")
row_col      <- ifelse(seq_len(nrow(mat)) == gbm_idx, "#B81D24", INK_BLACK)

ht <- Heatmap(
  mat,
  name = "C-index",
  col = col_fun,
  na_col = "#E8E8E8",
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  column_split = factor(colnames(mat), levels = colnames(mat)),
  column_title = NULL,
  column_gap = unit(0.85, "mm"),
  border = TRUE,
  border_gp = gpar(col = INK_BLACK, lwd = 0.70),
  rect_gp = gpar(col = "white", lwd = 0.35),
  row_names_side = "left",
  row_names_gp = gpar(fontsize = 5.0, fontface = row_fontface, col = row_col, fontfamily = FONT_FAMILY),
  row_names_max_width = unit(39.0, "mm"),
  show_column_names = FALSE,
  top_annotation = top_ha,
  right_annotation = right_ha,
  width  = ncol(mat) * cw + unit(1.7, "mm"),
  height = nrow(mat) * ch,
  cell_fun = function(j, i, x, y, width, height, fill) {
    v <- mat[i, j]
    if (is.finite(v)) {
      grid.text(sprintf("%.3f", v), x, y,
                gp = gpar(fontsize = 4.4, fontface = if (i == gbm_idx) "bold" else "plain",
                          col = INK_BLACK, fontfamily = FONT_FAMILY))
    }
  },
  show_heatmap_legend = FALSE
)

# Explicit native ComplexHeatmap legend stack matching 400-DPI original order:
# C-index continuous colorbar ON TOP, Cohort 3-swatch legend BELOW
lgd_cindex <- Legend(
  col_fun = col_fun,
  title = "C-index",
  title_gp = gpar(fontsize = 7.4, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY),
  labels_gp = gpar(fontsize = 6.6, col = INK_BLACK, fontfamily = FONT_FAMILY),
  at = c(0.50, 0.65, 0.80, 0.95),
  labels = c("0.50", "0.65", "0.80", "0.95"),
  legend_height = unit(24, "mm"),
  grid_width = unit(3.8, "mm"),
  border = NA
)

lgd_cohort <- Legend(
  labels = names(PAL_9A_COHORT),
  legend_gp = gpar(fill = unname(PAL_9A_COHORT), col = NA),
  title = "Cohort",
  title_gp = gpar(fontsize = 7.4, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY),
  labels_gp = gpar(fontsize = 6.6, col = INK_BLACK, fontfamily = FONT_FAMILY),
  grid_height = unit(3.6, "mm"),
  grid_width = unit(3.6, "mm")
)

draw_fn <- function() {
  draw(
    ht,
    annotation_legend_list = list(lgd_cindex, lgd_cohort),
    annotation_legend_side = "right",
    legend_gap = unit(5.0, "mm"),
    padding = unit(c(4.5, 1.5, 4.5, 1.5), "mm")
  )
  # Add white 3-decimal labels inside right mean-external-C-index bars + dashed crimson box around GBM
  n_r <- nrow(mat)
  y_gbm <- 1 - (gbm_idx - 0.5) / n_r
  h_row <- 1 / n_r

  decorate_annotation("MeanExt", {
    for (i in seq_len(n_r)) {
      yi <- 1 - (i - 0.5) / n_r
      if (is.finite(mean_ext[i])) {
        grid.text(
          sprintf("%.3f", mean_ext[i]),
          x = unit(mean_ext[i] - 0.03, "native"),
          y = unit(yi, "npc"),
          just = c("right", "center"),
          gp = gpar(fontsize = 4.3, fontface = if (i == gbm_idx) "bold" else "plain",
                    col = "white", fontfamily = FONT_FAMILY)
        )
      }
    }
    grid.rect(
      x = unit(0.5, "npc"), y = unit(y_gbm, "npc"),
      width = unit(1.0, "npc"), height = unit(h_row * 1.12, "npc"),
      gp = gpar(fill = NA, col = "#D62728", lty = "dashed", lwd = 0.85)
    )
  })
  for (s in 1:3) {
    decorate_heatmap_body("C-index", column_slice = s, {
      grid.rect(
        x = unit(0.5, "npc"), y = unit(y_gbm, "npc"),
        width = unit(1.0, "npc"), height = unit(h_row * 1.12, "npc"),
        gp = gpar(fill = NA, col = "#D62728", lty = "dashed", lwd = 0.85)
      )
    })
  }
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig09", "fig09_A.pdf"), 4.66, 10.72, draw_fn = draw_fn)
