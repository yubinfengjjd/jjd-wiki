#!/usr/bin/env Rscript
# Template: stacked-cox-phhatch-roe-heatmap (Iron Law 7/8 Gold)
# Interfaces: subgroup-effect-table.csv (Cox HR + PH violation hatch) + cell-proportion-stats.csv (multi-tier Ro/e)

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(grid)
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
if (is.null(data_dir) || is.null(out_dir)) stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  ov <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(ov)) if (!is.null(ov[[k]])) style[[k]] <- ov[[k]]
}

cox_csv <- file.path(data_dir, "subgroup-effect-table.csv")
roe_csv <- file.path(data_dir, "cell-proportion-stats.csv")
stopifnot(file.exists(cox_csv), file.exists(roe_csv))

cox_df <- as.data.frame(readr::read_csv(cox_csv, show_col_types = FALSE))
roe_df <- as.data.frame(readr::read_csv(roe_csv, show_col_types = FALSE))
stopifnot(all(c("label", "estimate") %in% colnames(cox_df)))
stopifnot(all(c("group", "cell_type", "roe_value") %in% colnames(roe_df)))

cox_df$label <- as.character(cox_df$label)
cox_df$estimate <- suppressWarnings(as.numeric(cox_df$estimate))
cox_df$ph_violated <- if ("ph_violated" %in% colnames(cox_df)) {
  tolower(as.character(cox_df$ph_violated)) %in% c("true", "1", "yes", "t")
} else {
  is.na(cox_df$estimate)
}
cox_df$p_num <- if ("p" %in% colnames(cox_df)) suppressWarnings(as.numeric(cox_df$p)) else NA_real_

col_ord <- unique(cox_df$label)
nc <- length(col_ord)
log2hr <- setNames(rep(NA_real_, nc), col_ord)
ph_flag <- setNames(rep(FALSE, nc), col_ord)
sig_lbl <- setNames(rep("", nc), col_ord)

for (i in seq_len(nrow(cox_df))) {
  cl <- cox_df$label[i]
  ph_flag[cl] <- isTRUE(cox_df$ph_violated[i]) || !is.finite(cox_df$estimate[i]) || cox_df$estimate[i] <= 0
  if (!ph_flag[cl]) {
    log2hr[cl] <- log2(cox_df$estimate[i])
    pv <- cox_df$p_num[i]
    if (is.finite(pv)) {
      sig_lbl[cl] <- if (pv < 0.001) "***" else if (pv < 0.01) "**" else if (pv < 0.05) "*" else ""
    }
  }
}

cox_mat <- matrix(log2hr, nrow = 1, dimnames = list("Cox log2(HR)", col_ord))
hr_lim <- max(0.8, min(2.5, max(abs(log2hr[is.finite(log2hr)]), 0.8)))
col_cox <- circlize::colorRamp2(c(-hr_lim, 0, hr_lim), c("#2166AC", "#F7F7F7", "#B2182B"))

ht_cox <- ComplexHeatmap::Heatmap(
  cox_mat,
  name = "log2(HR)",
  col = col_cox,
  na_col = "#E5E7EB",
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  show_column_names = FALSE,
  row_names_side = "left",
  row_names_gp = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111"),
  rect_gp = grid::gpar(col = "#555555", lwd = 0.6),
  height = grid::unit(0.62, "cm"),
  cell_fun = function(j, i, x, y, width, height, fill) {
    cl <- colnames(cox_mat)[j]
    if (isTRUE(ph_flag[cl])) {
      for (off in c(-0.32, 0, 0.32)) {
        grid::grid.segments(
          x0 = x - 0.45 * width + max(0, off) * width,
          y0 = y - 0.45 * height + max(0, -off) * height,
          x1 = x + 0.45 * width + min(0, off) * width,
          y1 = y + 0.45 * height + min(0, -off) * height,
          gp = grid::gpar(col = "#6B7280", lwd = 0.7)
        )
      }
    } else if (nzchar(sig_lbl[cl])) {
      grid::grid.text(sig_lbl[cl], x, y, gp = grid::gpar(fontsize = 8.5, fontface = "bold", col = "#111111"))
    }
  },
  heatmap_legend_param = list(
    title = "log2(HR)",
    title_gp = grid::gpar(fontsize = 7.0, fontface = "bold"),
    labels_gp = grid::gpar(fontsize = 6.4),
    legend_height = grid::unit(1.6, "cm"),
    grid_width = grid::unit(0.26, "cm")
  )
)

roe_df$group <- as.character(roe_df$group)
roe_df$cell_type <- as.character(roe_df$cell_type)
roe_df$roe_value <- as.numeric(roe_df$roe_value)
stopifnot(all(is.finite(roe_df$roe_value) & roe_df$roe_value >= 0))

if ("tier" %in% colnames(roe_df)) {
  roe_df$tier <- as.character(roe_df$tier)
} else if (any(grepl("::", roe_df$group, fixed = TRUE))) {
  sp <- strsplit(roe_df$group, "::", fixed = TRUE)
  roe_df$tier <- vapply(sp, function(x) if (length(x) >= 2) x[1] else "Ro/e", character(1))
  roe_df$group <- vapply(sp, function(x) if (length(x) >= 2) x[2] else x[1], character(1))
} else {
  roe_df$tier <- "Ro/e"
}

tiers <- unique(roe_df$tier)
roe_cap <- max(2.0, min(4.0, as.numeric(quantile(roe_df$roe_value, 0.98, na.rm = TRUE))))
col_roe <- circlize::colorRamp2(c(0, 0.8, 1.0, 1.5, roe_cap), c("#FFFFFF", "#FEF0D9", "#FDCC8A", "#FC8D59", "#B30000"))

max_ch <- max(nchar(col_ord))
col_fs <- max(5.8, min(7.6, 8.2 - max(0, nc - 10) * 0.10 - max(0, max_ch - 14) * 0.08))
num_fs <- max(5.2, min(6.8, 7.2 - max(0, nc - 10) * 0.12))

ht_list <- ht_cox
total_roe_rows <- 0L
for (ti in seq_along(tiers)) {
  tnm <- tiers[ti]
  sub <- roe_df[roe_df$tier == tnm, , drop = FALSE]
  r_ord <- unique(sub$group)
  total_roe_rows <- total_roe_rows + length(r_ord)
  mat <- matrix(0.0, nrow = length(r_ord), ncol = nc, dimnames = list(r_ord, col_ord))
  agg <- sub %>% dplyr::group_by(group, cell_type) %>% dplyr::summarise(v = mean(roe_value, na.rm = TRUE), .groups = "drop")
  for (k in seq_len(nrow(agg))) {
    if (agg$cell_type[k] %in% col_ord) mat[agg$group[k], agg$cell_type[k]] <- agg$v[k]
  }
  is_last <- (ti == length(tiers))
  ht_i <- ComplexHeatmap::Heatmap(
    mat,
    name = if (ti == 1L) "Ro/e" else paste0("Ro/e_", ti),
    show_heatmap_legend = (ti == 1L),
    col = col_roe,
    cluster_rows = FALSE,
    cluster_columns = FALSE,
    show_column_names = is_last,
    column_names_rot = 45,
    column_names_gp = grid::gpar(fontsize = col_fs, col = "#111111"),
    row_names_side = "left",
    row_names_gp = grid::gpar(fontsize = 7.4, col = "#111111"),
    row_title = tnm,
    row_title_gp = grid::gpar(fontsize = 7.4, fontface = "bold", col = "#111111"),
    rect_gp = grid::gpar(col = "#777777", lwd = 0.5),
    height = grid::unit(length(r_ord) * 0.52, "cm"),
    cell_fun = function(j, i, x, y, width, height, fill) {
      v <- mat[i, j]
      txt_col <- if (v > 1.8) "#FFFFFF" else "#111111"
      grid::grid.text(sprintf("%.2f", v), x, y, gp = grid::gpar(fontsize = num_fs, col = txt_col))
    },
    heatmap_legend_param = list(
      title = "Ro/e",
      title_gp = grid::gpar(fontsize = 7.0, fontface = "bold"),
      labels_gp = grid::gpar(fontsize = 6.4),
      legend_height = grid::unit(1.6, "cm"),
      grid_width = grid::unit(0.26, "cm")
    )
  )
  ht_list <- ht_list %v% ht_i
}

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(5.6, min(11.5, 2.2 + nc * 0.44))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.4, min(7.8, 1.55 + total_roe_rows * 0.28 + max_ch * 0.045))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

draw_fn <- function() {
  ComplexHeatmap::draw(
    ht_list,
    ht_gap = grid::unit(0.22, "cm"),
    heatmap_legend_side = "right",
    merge_legend = FALSE,
    padding = grid::unit(c(4, 6, 4, 4), "mm")
  )
}

png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white"); draw_fn(); dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white"); draw_fn(); dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white"); draw_fn(); dev.off()
