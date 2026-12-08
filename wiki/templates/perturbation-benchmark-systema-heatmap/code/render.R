#!/usr/bin/env Rscript
# Template: perturbation-benchmark-systema-heatmap (craft_tier: gold)
# Interface: perturbation-benchmark-score-table.csv
#   Required: model_name, model_category, dataset_id, split_regime, perturbation,
#             metric_name, reference_frame, metric_value, higher_is_better, n_genes_eval
#   Optional: baseline_delta
# Native ComplexHeatmap renderer with white cell borders, reference_frame splits,
# explicit physical cell geometry (Iron Law 12), centered colorbar (Iron Law 6/8B),
# raw metric values inside cells, and right composite score barplot overlaid with
# a bold dashed crimson Simple-Baseline threshold line.

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(grid)
})

parse_cli <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  res <- list(data = NULL, out = NULL, style = NULL)
  i <- 1L
  while (i <= length(args)) {
    k <- args[i]
    if (k == "--data"  && i < length(args)) { res$data  <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--out"   && i < length(args)) { res$out   <- args[i + 1L]; i <- i + 2L; next }
    if (k == "--style" && i < length(args)) { res$style <- args[i + 1L]; i <- i + 2L; next }
    stop(sprintf("Unknown or incomplete CLI argument: %s", k))
  }
  if (is.null(res$data) || is.null(res$out)) {
    stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
  }
  res
}

fmt_minus <- function(x) gsub("-", "\u2212", x, fixed = TRUE)

truncate_label <- function(s, max_chars = 24L) {
  s <- as.character(s)
  ifelse(
    nchar(s) > max_chars,
    paste0(substr(s, 1L, max_chars - 7L), "\u2026", substr(s, nchar(s) - 5L, nchar(s))),
    s
  )
}

parse_bool <- function(x) {
  s <- tolower(trimws(as.character(x)))
  if (any(!s %in% c("true", "false", "1", "0", "t", "f"))) {
    stop("Invalid boolean value in higher_is_better column (expected true/false).")
  }
  s %in% c("true", "1", "t")
}

pretty_frame <- function(x) {
  m <- c(
    "systema_pert_mean" = "Systema\n(Debiased)",
    "ctrl_mean"         = "Ctrl-Mean\n(Naive)",
    "distribution"      = "Distribution",
    "raw_expression"    = "Raw Expr."
  )
  ifelse(x %in% names(m), unname(m[x]), truncate_label(x, 16L))
}

pretty_metric <- function(name, hib) {
  short_map <- c(
    "pearson_delta_systema"          = "Pearson \u0394 (Sys)",
    "pearson_delta_systema_top20_de" = "Pearson \u0394 Top20 (Sys)",
    "pds_discrimination"             = "PDS Discrim.",
    "pearson_delta_ctrl"             = "Pearson \u0394 (Ctrl)",
    "pearson_delta_ctrl_top20_de"    = "Pearson \u0394 Top20 (Ctrl)",
    "direction_acc_top20"            = "Dir. Acc. Top20",
    "de_f1_overlap"                  = "DE F1 Overlap",
    "edistance"                      = "E-distance",
    "mmd_rbf"                        = "RBF-MMD",
    "mse_all"                        = "MSE (All)",
    "mse_top20_de"                   = "MSE (Top20 DE)"
  )
  base_lbl <- ifelse(name %in% names(short_map), unname(short_map[name]), truncate_label(name, 22L))
  arrow_ch <- ifelse(hib, " (\u2191)", " (\u2193)")
  paste0(base_lbl, arrow_ch)
}

pretty_cat <- function(x) {
  m <- c(
    "gnn_perturbation" = "GNN Perturbation",
    "generative_flow"  = "Generative Flow",
    "grn_mechanistic"  = "GRN Mechanistic",
    "foundation_model" = "Foundation Model",
    "baseline_linear"  = "Baseline (Linear)",
    "baseline_null"    = "Baseline (Null)"
  )
  ifelse(x %in% names(m), unname(m[x]), truncate_label(x, 20L))
}

fmt_cell_val <- function(v) {
  if (!is.finite(v)) return("NA")
  av <- abs(v)
  s <- if (av >= 10) {
    formatC(v, format = "f", digits = 1L)
  } else if (av >= 1) {
    formatC(v, format = "f", digits = 2L)
  } else {
    formatC(v, format = "f", digits = 2L)
  }
  fmt_minus(s)
}

script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- if (length(script_arg) > 0L) {
  dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]), mustWork = FALSE)))
} else {
  getwd()
}

cli <- parse_cli()
spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
defaults <- spec$style
style <- defaults

if (!is.null(cli$style) && nzchar(cli$style)) {
  if (!file.exists(cli$style)) stop(sprintf("Style file not found: %s", cli$style))
  ov <- jsonlite::fromJSON(cli$style, simplifyVector = FALSE)
  if (!is.list(ov)) stop("Style override JSON must be an object.")
  unknown_keys <- setdiff(names(ov), names(defaults))
  if (length(unknown_keys) > 0L) {
    stop(sprintf("Unknown style key(s): %s", paste(unknown_keys, collapse = ", ")))
  }
  for (nm in names(ov)) {
    style[[nm]] <- ov[[nm]]
  }
}

dpi_val        <- as.integer(style$dpi)
cell_w_mm      <- as.numeric(style$cell_w_mm)
cell_h_mm      <- as.numeric(style$cell_h_mm)
pert_filter    <- trimws(as.character(style$perturbation_filter))
base_cats      <- unlist(style$baseline_categories)
show_vals      <- isTRUE(style$show_cell_values)
sort_comp      <- isTRUE(style$sort_by_composite)
font_family    <- as.character(style$font_family)
base_size      <- as.numeric(style$base_size)

if (is.na(dpi_val) || dpi_val < 72L || dpi_val > 1200L) stop("Invalid dpi.")
if (!is.finite(cell_w_mm) || cell_w_mm < 5 || cell_w_mm > 35) stop("Invalid cell_w_mm.")
if (!is.finite(cell_h_mm) || cell_h_mm < 4 || cell_h_mm > 25) stop("Invalid cell_h_mm.")

csv_path <- file.path(cli$data, "perturbation-benchmark-score-table.csv")
if (!file.exists(csv_path)) stop(sprintf("Required input table not found: %s", basename(csv_path)))

df_raw <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE, progress = FALSE))
req_cols <- c("model_name", "model_category", "dataset_id", "split_regime",
              "perturbation", "metric_name", "reference_frame", "metric_value",
              "higher_is_better", "n_genes_eval")
missing_cols <- setdiff(req_cols, colnames(df_raw))
if (length(missing_cols) > 0L) {
  stop(sprintf("Missing required column(s) in perturbation-benchmark-score-table.csv: %s", paste(missing_cols, collapse = ", ")))
}
if (nrow(df_raw) < 2L) stop("Input table must contain at least 2 rows.")

df <- df_raw %>%
  dplyr::mutate(
    model_name       = trimws(as.character(model_name)),
    model_category   = trimws(as.character(model_category)),
    dataset_id       = trimws(as.character(dataset_id)),
    split_regime     = trimws(as.character(split_regime)),
    perturbation     = trimws(as.character(perturbation)),
    metric_name      = trimws(as.character(metric_name)),
    reference_frame  = trimws(as.character(reference_frame)),
    metric_value     = suppressWarnings(as.numeric(metric_value)),
    hib              = parse_bool(higher_is_better),
    n_genes_eval     = suppressWarnings(as.integer(n_genes_eval))
  )

if (any(!is.finite(df$metric_value))) stop("Non-finite values detected in metric_value column.")

# Select ALL_MACRO_MEAN when present, else macro-average across perturbations deterministically
agg_mode <- "macro_mean_across_perturbations"
if (nzchar(pert_filter) && any(df$perturbation == pert_filter)) {
  df_use <- df %>% dplyr::filter(perturbation == pert_filter)
  agg_mode <- paste0("filtered_", pert_filter)
} else {
  df_use <- df
}

df_agg <- df_use %>%
  dplyr::group_by(model_name, model_category, metric_name, reference_frame) %>%
  dplyr::summarise(
    metric_value = mean(metric_value, na.rm = TRUE),
    hib = dplyr::first(hib),
    .groups = "drop"
  )

# Canonical reference frame order putting Systema (Debiased) first!
frame_priority <- c("systema_pert_mean", "ctrl_mean", "distribution", "raw_expression")
obs_frames <- unique(df_agg$reference_frame)
ordered_frames <- c(intersect(frame_priority, obs_frames), sort(setdiff(obs_frames, frame_priority)))

metric_meta <- df_agg %>%
  dplyr::distinct(metric_name, reference_frame, hib) %>%
  dplyr::mutate(
    frame_ord = match(reference_frame, ordered_frames)
  ) %>%
  dplyr::arrange(frame_ord, metric_name)

model_meta <- df_agg %>%
  dplyr::distinct(model_name, model_category) %>%
  dplyr::arrange(model_name)

if (nrow(model_meta) < 2L || nrow(metric_meta) < 1L) {
  stop("Benchmark heatmap requires at least 2 models and 1 metric.")
}

# Build raw matrix & direction-harmonized [0, 1] min-max normalized matrix per metric
models_vec <- model_meta$model_name
metrics_vec <- metric_meta$metric_name
nr <- length(models_vec)
nc <- length(metrics_vec)

raw_mat <- matrix(NA_real_, nrow = nr, ncol = nc, dimnames = list(models_vec, metrics_vec))
for (k in seq_len(nrow(df_agg))) {
  raw_mat[df_agg$model_name[k], df_agg$metric_name[k]] <- df_agg$metric_value[k]
}

norm_mat <- matrix(NA_real_, nrow = nr, ncol = nc, dimnames = list(models_vec, metrics_vec))
for (j in seq_len(nc)) {
  v <- raw_mat[, j]
  hib_j <- metric_meta$hib[j]
  v_dir <- if (hib_j) v else -v
  fin <- is.finite(v_dir)
  if (sum(fin) >= 2L && diff(range(v_dir[fin])) > 1e-12) {
    rng <- range(v_dir[fin])
    norm_mat[fin, j] <- (v_dir[fin] - rng[1L]) / (rng[2L] - rng[1L])
  } else {
    norm_mat[fin, j] <- 0.5
  }
}

# Composite score = mean direction-harmonized score across all metrics (pure algebraic rank summary)
comp_scores <- rowMeans(norm_mat, na.rm = TRUE)
model_meta$composite <- as.numeric(comp_scores[model_meta$model_name])
model_meta$is_baseline <- model_meta$model_category %in% base_cats

if (sort_comp) {
  ord <- order(-model_meta$composite, model_meta$model_name)
  model_meta <- model_meta[ord, , drop = FALSE]
  raw_mat  <- raw_mat[model_meta$model_name, , drop = FALSE]
  norm_mat <- norm_mat[model_meta$model_name, , drop = FALSE]
}

# Determine strongest simple baseline threshold for crimson dashed red line!
base_rows <- model_meta %>% dplyr::filter(is_baseline)
baseline_threshold <- if (nrow(base_rows) > 0L) max(base_rows$composite, na.rm = TRUE) else NA_real_
best_baseline_name <- if (nrow(base_rows) > 0L) {
  base_rows$model_name[which.max(base_rows$composite)]
} else {
  NULL
}

# Clean collision-safe display labels
row_disp <- make.unique(truncate_label(model_meta$model_name, 24L), sep = "#")
col_disp <- make.unique(pretty_metric(metric_meta$metric_name, metric_meta$hib), sep = "#")
rownames(raw_mat) <- row_disp
rownames(norm_mat) <- row_disp
colnames(raw_mat) <- col_disp
colnames(norm_mat) <- col_disp

col_split_fac <- factor(
  pretty_frame(metric_meta$reference_frame),
  levels = pretty_frame(ordered_frames)
)

# Color mapping for model categories (supports arbitrary extra custom categories cleanly)
cat_pal_raw <- unlist(style$category_palette)
obs_cats <- unique(model_meta$model_category)
extra_cats <- setdiff(obs_cats, names(cat_pal_raw))
if (length(extra_cats) > 0L) {
  extra_cols <- grDevices::colorRampPalette(c("#E69F00", "#56B4E9", "#009E73", "#CC79A7"))(length(extra_cats))
  names(extra_cols) <- extra_cats
  cat_pal_raw <- c(cat_pal_raw, extra_cols)
}
cat_disp <- pretty_cat(model_meta$model_category)
cat_levels <- unique(cat_disp)
cat_col_named <- setNames(
  as.character(cat_pal_raw[model_meta$model_category[match(cat_levels, cat_disp)]]),
  cat_levels
)

# Left annotation: Model Category strip
left_ha <- ComplexHeatmap::rowAnnotation(
  Category = factor(cat_disp, levels = cat_levels),
  col = list(Category = cat_col_named),
  simple_anno_size = grid::unit(3.6, "mm"),
  border = TRUE,
  gp = grid::gpar(col = "#FFFFFF", lwd = 0.9),
  show_annotation_name = TRUE,
  annotation_name_gp = grid::gpar(fontsize = base_size * 0.85, fontface = "bold", col = "#111111", fontfamily = font_family),
  annotation_name_rot = 45,
  annotation_legend_param = list(
    title = "Model Category",
    title_gp = grid::gpar(fontsize = base_size * 0.88, fontface = "bold", col = "#111111", fontfamily = font_family),
    labels_gp = grid::gpar(fontsize = base_size * 0.82, col = "#111111", fontfamily = font_family),
    border = "#1A1A1A",
    nrow = if (length(cat_levels) <= 4L) 1L else 2L
  )
)

# Right annotation: Composite Score horizontal barplot + dashed crimson baseline line!
bar_fills <- ifelse(
  model_meta$is_baseline,
  as.character(style$bar_baseline_color),
  ifelse(
    is.finite(baseline_threshold) & (model_meta$composite > baseline_threshold + 1e-6),
    as.character(style$bar_beat_color),
    as.character(style$bar_model_color)
  )
)
bar_vals <- model_meta$composite
bar_max <- max(1.24, max(bar_vals, na.rm = TRUE) * 1.24)

right_ha <- ComplexHeatmap::rowAnnotation(
  Composite = ComplexHeatmap::anno_barplot(
    bar_vals,
    ylim = c(0, bar_max),
    gp = grid::gpar(fill = bar_fills, col = "#1A1A1A", lwd = 0.55),
    bar_width = 0.68,
    border = TRUE,
    axis_param = list(
      at = c(0, 0.5, 1.0),
      labels = c("0.0", "0.5", "1.0"),
      gp = grid::gpar(fontsize = base_size * 0.78, col = "#111111", fontfamily = font_family)
    )
  ),
  annotation_label = "Composite Score",
  annotation_name_side = "top",
  annotation_name_offset = grid::unit(6.0, "mm"),
  annotation_name_rot = 0,
  annotation_name_gp = grid::gpar(fontsize = base_size * 0.88, fontface = "bold", col = "#111111", fontfamily = font_family),
  width = grid::unit(38, "mm")
)

# Color ramp for direction-harmonized [0, 1] performance
col_fun <- circlize::colorRamp2(
  c(0.0, 0.5, 1.0),
  c(as.character(style$hm_low_color), as.character(style$hm_mid_color), as.character(style$hm_high_color))
)

cell_fs <- max(6.4, min(base_size * 0.80, 9.2 - max(0, nc - 9) * 0.18))
row_fs  <- max(7.2, min(base_size * 0.92, 10.0 - max(0, nr - 8) * 0.16))
col_fs  <- max(7.0, min(base_size * 0.86, 9.4 - max(0, nc - 9) * 0.14))

row_faces <- ifelse(model_meta$is_baseline, "italic", "bold")
row_cols  <- ifelse(model_meta$is_baseline, "#4A5568", "#111111")

ht <- ComplexHeatmap::Heatmap(
  norm_mat,
  name = "RelScore",
  col = col_fun,
  na_col = "#ECEFF1",
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  width  = nc * grid::unit(cell_w_mm, "mm"),
  height = nr * grid::unit(cell_h_mm, "mm"),
  column_split = col_split_fac,
  column_gap = grid::unit(2.4, "mm"),
  column_title_side = "top",
  column_title_gp = grid::gpar(fontsize = base_size * 0.90, fontface = "bold", col = "#111111", fontfamily = font_family),
  border = TRUE,
  border_gp = grid::gpar(col = "#1A1A1A", lwd = 0.95),
  rect_gp = grid::gpar(col = "#FFFFFF", lwd = 1.45),
  left_annotation = left_ha,
  right_annotation = right_ha,
  row_names_side = "left",
  row_names_gp = grid::gpar(fontsize = row_fs, fontface = row_faces, col = row_cols, fontfamily = font_family),
  column_names_side = "bottom",
  column_names_rot = 42,
  column_names_gp = grid::gpar(fontsize = col_fs, col = "#111111", fontfamily = font_family),
  cell_fun = if (show_vals) {
    function(j, i, x, y, width, height, fill) {
      nv <- norm_mat[i, j]
      rv <- raw_mat[i, j]
      txt_col <- if (is.finite(nv) && nv >= 0.62) "#FFFFFF" else "#111111"
      grid::grid.text(
        fmt_cell_val(rv), x, y,
        gp = grid::gpar(fontsize = cell_fs, fontface = "plain", col = txt_col, fontfamily = font_family)
      )
    }
  } else {
    NULL
  },
  heatmap_legend_param = list(
    title = "Normalized Performance (0 = Worst, 1 = Best)",
    direction = "horizontal",
    title_position = "topcenter",
    title_gp = grid::gpar(fontsize = base_size * 0.86, fontface = "bold", col = "#111111", fontfamily = font_family),
    labels_gp = grid::gpar(fontsize = base_size * 0.80, col = "#111111", fontfamily = font_family),
    at = c(0, 0.5, 1.0),
    labels = c("0.0", "0.5", "1.0"),
    legend_width = grid::unit(4.4, "cm"),
    grid_height = grid::unit(0.28, "cm"),
    border = "#1A1A1A"
  )
)

# Compute tight adaptive canvas dimensions from explicit cell geometry + labels
max_r_chars <- max(nchar(row_disp))
max_c_chars <- max(nchar(col_disp))
auto_w <- (nc * cell_w_mm + 46 + max_r_chars * 2.0 + length(unique(col_split_fac)) * 2.4 + 14) / 25.4
auto_h <- (nr * cell_h_mm + 42 + max_c_chars * 1.25 + 10) / 25.4
w_in <- if (!is.null(style$width_in) && is.finite(as.numeric(style$width_in))) as.numeric(style$width_in) else max(7.4, min(16.0, auto_w))
h_in <- if (!is.null(style$height_in) && is.finite(as.numeric(style$height_in))) as.numeric(style$height_in) else max(4.1, min(11.5, auto_h))

draw_full <- function() {
  ht_drawn <- ComplexHeatmap::draw(
    ht,
    heatmap_legend_side = "bottom",
    annotation_legend_side = "bottom",
    align_heatmap_legend = "heatmap_center",
    merge_legend = FALSE,
    column_title = if (nzchar(as.character(style$title))) as.character(style$title) else NULL,
    column_title_gp = grid::gpar(fontsize = base_size * 1.15, fontface = "bold", col = "#111111", fontfamily = font_family),
    padding = grid::unit(c(4, 5, 6, 6), "mm")
  )
  # Decorate right Composite barplot with clean numeric labels AND crimson dashed Simple-Baseline red line!
  ComplexHeatmap::decorate_annotation("Composite", {
    if (is.finite(baseline_threshold)) {
      grid::grid.lines(
        x = grid::unit(c(baseline_threshold, baseline_threshold), "native"),
        y = grid::unit(c(0, 1), "npc"),
        gp = grid::gpar(col = as.character(style$baseline_line_color), lty = 2, lwd = 2.0)
      )
      grid::grid.text(
        sprintf("Baseline: %.2f", baseline_threshold),
        x = grid::unit(baseline_threshold, "native"),
        y = grid::unit(1, "npc") + grid::unit(1.4, "mm"),
        just = c("center", "bottom"),
        gp = grid::gpar(fontsize = base_size * 0.74, fontface = "bold",
                        col = as.character(style$baseline_line_color), fontfamily = font_family)
      )
    }
    # Zero-collision score labels relative to the dashed baseline line:
    # - Bars >= baseline_threshold (or tiny < 0.25): crisp dark label cleanly to the RIGHT of bar end
    # - Mid bars below baseline_threshold (0.25 <= v < baseline): bold white label cleanly INSIDE bar end
    for (idx in seq_len(nr)) {
      y_pos <- nr - idx + 1
      v <- bar_vals[idx]
      put_inside <- is.finite(v) && (v >= 0.25) && is.finite(baseline_threshold) && (v < baseline_threshold - 1e-6)
      if (put_inside) {
        grid::grid.text(
          formatC(v, format = "f", digits = 2L),
          x = grid::unit(v, "native") - grid::unit(1.5, "mm"),
          y = grid::unit(y_pos, "native"),
          just = "right",
          gp = grid::gpar(fontsize = base_size * 0.74, fontface = "bold",
                          col = "#FFFFFF", fontfamily = font_family)
        )
      } else {
        grid::grid.text(
          formatC(v, format = "f", digits = 2L),
          x = grid::unit(v, "native") + grid::unit(1.6, "mm"),
          y = grid::unit(y_pos, "native"),
          just = "left",
          gp = grid::gpar(fontsize = base_size * 0.74, fontface = if (model_meta$is_baseline[idx]) "italic" else "bold",
                          col = "#111111", fontfamily = font_family)
        )
      }
    }
  })
  invisible(ht_drawn)
}

dir.create(cli$out, recursive = TRUE, showWarnings = FALSE)
png_path <- file.path(cli$out, "figure.png")
pdf_path <- file.path(cli$out, "figure.pdf")
svg_path <- file.path(cli$out, "figure.svg")

grDevices::png(png_path, width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white")
draw_full()
grDevices::dev.off()

grDevices::cairo_pdf(pdf_path, width = w_in, height = h_in, bg = "white")
draw_full()
grDevices::dev.off()

if (requireNamespace("svglite", quietly = TRUE)) {
  svglite::svglite(svg_path, width = w_in, height = h_in, bg = "white")
  draw_full()
  grDevices::dev.off()
} else {
  grDevices::svg(svg_path, width = w_in, height = h_in, bg = "white")
  draw_full()
  grDevices::dev.off()
}

models_beating_baseline <- if (is.finite(baseline_threshold)) {
  model_meta$model_name[!model_meta$is_baseline & model_meta$composite > baseline_threshold + 1e-6]
} else {
  character(0)
}

params_used <- list(
  template_id = "perturbation-benchmark-systema-heatmap",
  interface = "perturbation-benchmark-score-table",
  input_file = basename(csv_path),
  aggregation_mode = agg_mode,
  n_models = nr,
  n_metrics = nc,
  reference_frames = ordered_frames,
  ranked_models = model_meta$model_name,
  composite_scores = setNames(as.list(round(model_meta$composite, 5)), model_meta$model_name),
  strongest_simple_baseline = best_baseline_name,
  baseline_composite_threshold = if (is.finite(baseline_threshold)) round(baseline_threshold, 5) else NULL,
  models_beating_simple_baseline = as.list(models_beating_baseline),
  canvas_in = list(width_in = round(w_in, 3), height_in = round(h_in, 3)),
  style_effective = style
)
jsonlite::write_json(
  params_used,
  path = file.path(cli$out, "params_used.json"),
  auto_unbox = TRUE,
  pretty = TRUE,
  null = "null"
)
