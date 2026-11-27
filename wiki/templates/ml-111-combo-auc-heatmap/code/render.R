suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
  library(readr)
  library(dplyr)
  library(tidyr)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
data_dir <- get_arg("--data")
out_dir  <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  override <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(override)) if (!is.null(override[[k]])) style[[k]] <- override[[k]]
}
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

auc_path <- if (file.exists(file.path(data_dir, "ml-multi-cohort-auc-matrix.csv"))) {
  file.path(data_dir, "ml-multi-cohort-auc-matrix.csv")
} else {
  file.path(data_dir, "ml_111_auc.csv")
}
raw_df <- readr::read_csv(auc_path, show_col_types = FALSE)

# Support both standard long interface (model_id, cohort, auc, mean_auc) and wide format
if (all(c("cohort", "auc") %in% colnames(raw_df))) {
  mcol <- if ("model_id" %in% colnames(raw_df)) "model_id" else "model"
  coh_lvls <- unique(as.character(raw_df$cohort))
  wide_df <- raw_df %>%
    dplyr::select(model = dplyr::all_of(mcol), cohort, auc) %>%
    tidyr::pivot_wider(names_from = cohort, values_from = auc)
  if ("mean_auc" %in% colnames(raw_df)) {
    m_map <- raw_df %>% dplyr::group_by(model = .data[[mcol]]) %>%
      dplyr::summarise(mean_auc = mean(mean_auc, na.rm = TRUE), .groups = "drop")
    wide_df <- dplyr::left_join(wide_df, m_map, by = "model")
  } else {
    wide_df$mean_auc <- rowMeans(as.matrix(wide_df[, coh_lvls, drop = FALSE]), na.rm = TRUE)
  }
  ord_df <- wide_df %>% dplyr::arrange(dplyr::desc(mean_auc))
  mat <- as.matrix(ord_df[, coh_lvls, drop = FALSE])
  rownames(mat) <- as.character(ord_df$model)
  colnames(mat) <- coh_lvls
  mean_auc <- as.numeric(ord_df$mean_auc)
} else {
  mcol <- if ("model" %in% colnames(raw_df)) "model" else "model_id"
  known_map <- c(
    "auc_train" = "Train",
    "auc_tcga_test" = "Test",
    "auc_meta_batch_combat_unlabeled" = "Meta(B)",
    "auc_meta_frozen_single_sample" = "Meta(F)"
  )
  present_cols <- intersect(names(known_map), colnames(raw_df))
  if (length(present_cols) < 2L) {
    present_cols <- setdiff(grep("^auc_", colnames(raw_df), value = TRUE), c("auc_mean_train_test_meta_batch", "auc_nested_oof"))
    col_labels <- sub("^auc_", "", present_cols)
  } else {
    col_labels <- unname(known_map[present_cols])
  }
  mean_col <- if ("auc_mean_train_test_meta_batch" %in% colnames(raw_df)) "auc_mean_train_test_meta_batch" else if ("mean_auc" %in% colnames(raw_df)) "mean_auc" else NULL
  if (!is.null(mean_col)) {
    raw_df$.sort_mean <- as.numeric(raw_df[[mean_col]])
  } else {
    raw_df$.sort_mean <- rowMeans(as.matrix(raw_df[, present_cols, drop = FALSE]), na.rm = TRUE)
  }
  ord_df <- raw_df[order(-raw_df$.sort_mean), , drop = FALSE]
  mat <- as.matrix(ord_df[, present_cols, drop = FALSE])
  rownames(mat) <- as.character(ord_df[[mcol]])
  colnames(mat) <- col_labels
  mean_auc <- as.numeric(ord_df$.sort_mean)
}

n_mod <- nrow(mat)
n_coh <- ncol(mat)
stopifnot(n_mod >= 3L, n_coh >= 2L, all(is.finite(mat)), all(is.finite(mean_auc)))

# Adaptive canvas height for swapped dataset sizes while locking 111-model npj gold proportions
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(5.6, 3.6 + n_coh * 0.55)
h_in <- if (!is.null(style$height_in) && n_mod > 50L) as.numeric(style$height_in) else max(4.8, min(20.0, 1.85 + n_mod * 0.162))

base_pal <- c("#2E5B88", "#479DB0", "#52A66E", "#A7D88A", "#D9822B", "#8C6BB1", "#C44E3A", "#5A7EA3")
pal_coh <- setNames(base_pal[seq_len(n_coh)], colnames(mat))

# Untruncated 6-stop 0.50-anchored ramp preserving <0.50 deep navy cells honestly
col_fun <- circlize::colorRamp2(
  c(0.25, 0.45, 0.50, 0.65, 0.78, 0.98),
  c("#1D4E89", "#6BAED6", "#D9E6F2", "#E8B98A", "#C44E3A", "#8B1A1A")
)

row_fs  <- if (n_mod >= 80L) 10.0 else if (n_mod >= 30L) 9.2 else 9.6
cell_fs <- if (n_mod >= 80L) 6.3  else if (n_mod >= 30L) 7.2 else 8.0
bar_fs  <- if (n_mod >= 80L) 6.0  else 7.2
hm_w_mm <- max(34.0, n_coh * 10.2)
rn_w_mm <- max(48.0, min(74.0, max(nchar(rownames(mat))) * 2.25))

top_ha <- ComplexHeatmap::HeatmapAnnotation(
  Cohort = factor(colnames(mat), levels = colnames(mat)),
  col    = list(Cohort = pal_coh),
  show_annotation_name = FALSE,
  show_legend          = FALSE,
  simple_anno_size     = grid::unit(3.8, "mm"),
  gp                   = grid::gpar(col = "white", lwd = 0.85)
)

right_ha <- ComplexHeatmap::rowAnnotation(
  mean_bar = ComplexHeatmap::anno_barplot(
    mean_auc,
    baseline   = 0,
    ylim       = c(0, max(0.92, max(mean_auc) * 1.06)),
    bar_width  = 0.80,
    border     = FALSE,
    gp         = grid::gpar(fill = "#4682B4", col = NA),
    axis       = TRUE,
    axis_param = list(
      side = "bottom",
      at = c(0, 0.4, 0.8),
      labels = c("0", "0.4", "0.8"),
      gp = grid::gpar(fontsize = 7.4, col = "#111111")
    )
  ),
  width = grid::unit(21.5, "mm"),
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
  row_names_gp        = grid::gpar(fontsize = row_fs, fontface = "bold", col = "#111111"),
  row_names_max_width = grid::unit(rn_w_mm, "mm"),
  show_column_names   = TRUE,
  column_names_side   = "top",
  column_names_rot    = 0,
  column_names_centered = TRUE,
  column_names_gp     = grid::gpar(fontsize = 7.4, fontface = "bold", col = "#111111"),
  top_annotation      = top_ha,
  right_annotation    = right_ha,
  width               = grid::unit(hm_w_mm, "mm"),
  rect_gp             = grid::gpar(col = "white", lwd = 0.55),
  border              = "#111111",
  border_gp           = grid::gpar(col = "#111111", lwd = 0.80),
  show_heatmap_legend = FALSE,
  cell_fun = function(j, i, x, y, width, height, fill) {
    v <- mat[i, j]
    txt_col <- if (v < 0.44 || v >= 0.86) "#FFFFFF" else "#111111"
    grid::grid.text(sprintf("%.3f", v), x = x, y = y,
                    gp = grid::gpar(fontsize = cell_fs, fontface = "plain", col = txt_col))
  }
)

lgd_auc <- ComplexHeatmap::Legend(
  title        = NULL,
  col_fun      = col_fun,
  direction    = "horizontal",
  at           = c(0.25, 0.50, 0.75, 1.00),
  labels       = c("0.25", "0.50", "0.75", "1.00"),
  legend_width = grid::unit(30.0, "mm"),
  grid_height  = grid::unit(3.2, "mm"),
  border       = "#111111",
  labels_gp    = grid::gpar(fontsize = 7.2, col = "#111111")
)

draw_all <- function() {
  grid::grid.newpage()
  ComplexHeatmap::draw(
    ht,
    padding = grid::unit(c(20.0, 2.5, 4.5, 2.5), "mm"),
    newpage = FALSE
  )
  ComplexHeatmap::decorate_annotation("mean_bar", {
    y_pos <- (n_mod - seq_len(n_mod) + 0.5) / n_mod
    for (i in seq_len(n_mod)) {
      grid::grid.text(
        sprintf("%.3f", mean_auc[i]),
        x = grid::unit(max(0.18, mean_auc[i] - 0.025), "native"),
        y = grid::unit(y_pos[i], "npc"),
        just = c("right", "centre"),
        gp = grid::gpar(fontsize = bar_fs, fontface = "bold", col = "#FFFFFF")
      )
    }
    grid::grid.text(
      "Mean AUC",
      x = grid::unit(0.5, "npc"), y = grid::unit(1, "npc") + grid::unit(4.2, "mm"),
      just = c("centre", "bottom"),
      gp = grid::gpar(fontsize = 7.8, fontface = "bold", col = "#111111")
    )
  })
  ComplexHeatmap::decorate_heatmap_body("auc_hm", {
    grid::grid.text(
      "AUC",
      x = grid::unit(0.5, "npc") - grid::unit(17.0, "mm"),
      y = grid::unit(-8.0, "mm"),
      just = c("right", "centre"),
      gp = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111")
    )
    grid::pushViewport(grid::viewport(
      x = grid::unit(0.5, "npc"), y = grid::unit(-8.6, "mm"),
      just = c("centre", "centre")
    ))
    ComplexHeatmap::draw(lgd_auc)
    grid::popViewport()

    # Adaptive centered cohort legend cleanly below AUC bar
    coh_lbls <- colnames(mat)
    coh_cols <- unname(pal_coh[coh_lbls])
    step_mm  <- max(13.5, min(20.0, 56.0 / max(1, n_coh)))
    total_w  <- step_mm * n_coh
    x0_mm    <- -total_w / 2 + hm_w_mm / 2
    y_coh    <- -16.0
    grid::grid.text("Cohort", x = grid::unit(x0_mm - 2.5, "mm"), y = grid::unit(y_coh, "mm"),
                    just = c("right", "centre"), gp = grid::gpar(fontsize = 7.4, fontface = "bold", col = "#111111"))
    for (k in seq_along(coh_lbls)) {
      xk <- x0_mm + (k - 1) * step_mm
      grid::grid.rect(x = grid::unit(xk, "mm"), y = grid::unit(y_coh, "mm"),
                      width = grid::unit(3.0, "mm"), height = grid::unit(3.0, "mm"),
                      just = c("left", "centre"),
                      gp = grid::gpar(fill = coh_cols[k], col = "#111111", lwd = 0.45))
      grid::grid.text(coh_lbls[k], x = grid::unit(xk + 3.6, "mm"), y = grid::unit(y_coh, "mm"),
                      just = c("left", "centre"), gp = grid::gpar(fontsize = 7.0, col = "#111111"))
    }
  })
}

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white")
draw_all(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
draw_all(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
draw_all(); grDevices::dev.off()
