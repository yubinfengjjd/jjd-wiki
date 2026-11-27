#!/usr/bin/env Rscript
# ==============================================================================
# Template: roe-centered-colorbar-heatmap (Iron Law 7 Gold · Dual Mode)
# Mode 1 ("roe"):    cell-proportion-stats.csv (validates roe_value >= 0)
# Mode 2 ("zscore"): pathway-score-table.csv (signed z_score / score_ssgsea / score_ucell)
# Exact 0.0000 pt body-centered top horizontal colorbar via ComplexHeatmap::decorate_heatmap_body
# ==============================================================================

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

roe_csv <- file.path(data_dir, "cell-proportion-stats.csv")
zs_csv  <- file.path(data_dir, "pathway-score-table.csv")
mode <- if (!is.null(style$mode) && nzchar(as.character(style$mode))) {
  tolower(as.character(style$mode))
} else if (file.exists(roe_csv)) {
  "roe"
} else if (file.exists(zs_csv)) {
  "zscore"
} else {
  stop("Neither cell-proportion-stats.csv nor pathway-score-table.csv found in ", data_dir)
}
stopifnot(mode %in% c("roe", "zscore"))

# Helper: format trailing + / - on cell subtype names into clean plotmath superscripts (ZERO tofu!)
make_sup_expr <- function(nms, bold_target = character(0)) {
  out <- vector("list", length(nms))
  for (i in seq_along(nms)) {
    nm <- nms[i]
    is_hi <- nm %in% bold_target
    if (grepl("\\+", nm)) {
      parts <- strsplit(nm, "\\+", fixed = FALSE)[[1]]
      p1 <- parts[1]
      p2 <- if (length(parts) >= 2) trimws(paste(parts[-1], collapse = "+")) else ""
      txt <- if (nzchar(p2)) sprintf('"%s"^"+"*" %s"', p1, p2) else sprintf('"%s"^"+"', p1)
      out[[i]] <- parse(text = if (is_hi) paste0("bolditalic(", txt, ")") else txt)[[1]]
    } else {
      txt <- sprintf('"%s"', gsub('"', "'", nm, fixed = TRUE))
      out[[i]] <- parse(text = if (is_hi) paste0("bolditalic(", txt, ")") else txt)[[1]]
    }
  }
  as.expression(out)
}

fmt_minus <- function(x) gsub("-", "\u2212", x, fixed = TRUE)

if (mode == "roe") {
  stopifnot(file.exists(roe_csv))
  raw <- as.data.frame(readr::read_csv(roe_csv, show_col_types = FALSE))
  stopifnot(all(c("group", "cell_type", "roe_value") %in% colnames(raw)))
  raw$group <- as.character(raw$group)
  raw$cell_type <- as.character(raw$cell_type)
  raw$roe_value <- as.numeric(raw$roe_value)
  if (any(!is.finite(raw$roe_value)) || any(raw$roe_value < 0)) {
    stop("mode='roe' strictly requires finite non-negative roe_value >= 0!")
  }
  agg <- raw %>%
    dplyr::group_by(cell_type, group) %>%
    dplyr::summarise(val = mean(roe_value, na.rm = TRUE), .groups = "drop")
  row_ord <- unique(raw$cell_type)
  col_ord <- unique(raw$group)
  mat <- matrix(0.0, nrow = length(row_ord), ncol = length(col_ord), dimnames = list(row_ord, fmt_minus(col_ord)))
  for (k in seq_len(nrow(agg))) {
    mat[agg$cell_type[k], fmt_minus(agg$group[k])] <- agg$val[k]
  }
  sym_mat <- matrix("", nrow = nrow(mat), ncol = ncol(mat), dimnames = dimnames(mat))
  sym_mat[mat == 0] <- "-"
  sym_mat[mat > 0 & mat < 0.8] <- "+/-"
  sym_mat[mat >= 0.8 & mat < 1.0] <- "+"
  sym_mat[mat >= 1.0 & mat < 1.2] <- "++"
  sym_mat[mat >= 1.2 & mat < 1.5] <- "+++"
  sym_mat[mat >= 1.5] <- "++++"
  sym_mat[sym_mat == "-"] <- "\u2212"
  sym_mat[sym_mat == "+/-"] <- "+/\u2212"

  obs_max <- max(mat, na.rm = TRUE)
  top_val <- max(2.5, ceiling(obs_max * 10) / 10)
  stops_val <- c(0.00, 0.35, 0.70, 1.00, 1.0 + 0.22*(top_val-1.0), 1.0 + 0.48*(top_val-1.0),
                 1.0 + 0.72*(top_val-1.0), 1.0 + 0.90*(top_val-1.0), top_val)
  stops_hex <- c("#26355C", "#39638C", "#6C9FC1", "#C2D6E2", "#F4E3E4", "#D67B6B", "#A63F37", "#631722", "#4E0F19")
  col_fun <- circlize::colorRamp2(stops_val, stops_hex)
  at_vals <- unique(round(c(0, 0.5, 1.0, 1.5, 2.0, if (top_val > 2.4) round(top_val, 1)), 1))
  at_lbls <- as.character(at_vals)
  cbar_title <- "R o/e"
  hi_rows <- if (!is.null(style$highlight_rows)) unlist(style$highlight_rows) else character(0)
  cell_fn <- function(j, i, x, y, width, height, fill) {
    v <- mat[i, j]
    txt_col <- if (is.finite(v) && (v <= 0.38 || v >= 1.0 + 0.70*(top_val-1.0))) "white" else "#111111"
    grid::grid.text(sym_mat[i, j], x = x, y = y, gp = grid::gpar(fontsize = 9.2, col = txt_col, fontfamily = "sans"))
  }
} else {
  stopifnot(file.exists(zs_csv))
  raw <- as.data.frame(readr::read_csv(zs_csv, show_col_types = FALSE))
  val_col <- if ("z_score" %in% colnames(raw)) "z_score" else if ("score_ssgsea" %in% colnames(raw)) "score_ssgsea" else if ("score_ucell" %in% colnames(raw)) "score_ucell" else "score_aucell"
  stopifnot(val_col %in% colnames(raw), all(c("group", "pathway") %in% colnames(raw)))
  raw$row_key <- as.character(raw$group)
  raw$col_key <- as.character(raw$pathway)
  raw$val <- as.numeric(raw[[val_col]])
  stopifnot(all(is.finite(raw$val)))
  agg <- raw %>% dplyr::group_by(row_key, col_key) %>% dplyr::summarise(val = mean(val, na.rm = TRUE), .groups = "drop")
  row_ord <- unique(raw$row_key)
  col_ord <- unique(raw$col_key)
  mat <- matrix(0.0, nrow = length(row_ord), ncol = length(col_ord), dimnames = list(row_ord, fmt_minus(col_ord)))
  for (k in seq_len(nrow(agg))) mat[agg$row_key[k], fmt_minus(agg$col_key[k])] <- agg$val[k]

  v_lo <- min(mat, na.rm = TRUE)
  v_hi <- max(mat, na.rm = TRUE)
  if (v_lo >= 0) v_lo <- -0.5
  if (v_hi <= 0) v_hi <- 0.5
  col_fun <- circlize::colorRamp2(
    c(v_lo, v_lo * 0.5, 0, v_hi * 0.5, v_hi),
    c("#244278", "#7FAED3", "#F7F7F7", "#DE7A61", "#961A22")
  )
  at_vals <- unique(round(scales::pretty_breaks(n = 5)(c(v_lo, v_hi)), 1))
  at_vals <- at_vals[at_vals >= v_lo - 0.05 & at_vals <= v_hi + 0.05]
  at_lbls <- fmt_minus(as.character(at_vals))
  cbar_title <- "Z-score"
  hi_rows <- if (!is.null(style$highlight_rows)) unlist(style$highlight_rows) else character(0)
  cell_fn <- NULL
}

nr <- nrow(mat); nc <- ncol(mat)
max_r_ch <- max(nchar(rownames(mat)))
max_c_ch <- max(nchar(colnames(mat)))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(3.4, min(11.0, 1.6 + max_r_ch * 0.085 + nc * 0.55))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.2, min(12.0, 1.5 + max_c_ch * 0.055 + nr * 0.32))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

row_cols <- ifelse(rownames(mat) %in% hi_rows, "#96090D", "#111111")
row_expr <- make_sup_expr(rownames(mat), bold_target = hi_rows)
r_fs <- max(6.8, min(9.8, 9.6 - max(0, nr - 11) * 0.18 - max(0, max_r_ch - 14) * 0.08))
c_fs <- max(7.0, min(9.6, 9.2 - max(0, nc - 6) * 0.22))

ht <- ComplexHeatmap::Heatmap(
  mat,
  name = "hm_body",
  col = col_fun,
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  rect_gp = grid::gpar(col = "#3D3D3D", lwd = 0.75),
  border = TRUE,
  border_gp = grid::gpar(col = "#111111", lwd = 1.8),
  row_names_side = "left",
  row_labels = row_expr,
  row_names_gp = grid::gpar(fontsize = r_fs, col = row_cols, fontfamily = "sans"),
  row_names_max_width = grid::unit(min(55, 8 + max_r_ch * 2.1), "mm"),
  column_names_side = "bottom",
  column_names_rot = 45,
  column_names_gp = grid::gpar(fontsize = c_fs, col = "#111111", fontfamily = "sans"),
  column_names_max_height = grid::unit(min(40, 8 + max_c_ch * 1.8), "mm"),
  cell_fun = cell_fn,
  show_heatmap_legend = FALSE
)

bar_w_mm <- max(26, min(56, nc * 11))
bar_h_mm <- 3.2
lgd <- ComplexHeatmap::Legend(
  col_fun      = col_fun,
  title        = NULL,
  direction    = "horizontal",
  at           = at_vals,
  labels       = at_lbls,
  labels_gp    = grid::gpar(fontsize = 6.8, col = "#111111", fontfamily = "sans"),
  legend_width = grid::unit(bar_w_mm, "mm"),
  grid_height  = grid::unit(bar_h_mm, "mm"),
  border       = "#111111",
  tick_length  = grid::unit(1.1, "mm")
)

draw_fn <- function() {
  ComplexHeatmap::draw(ht, padding = grid::unit(c(4, 3, 13.5, 4), "mm"))
  ComplexHeatmap::decorate_heatmap_body("hm_body", {
    grid::grid.rect(gp = grid::gpar(fill = NA, col = "#111111", lwd = 1.8))
    # Left & bottom crisp short black ticks
    for (r_i in seq_len(nr)) {
      yy <- (nr - r_i + 0.5) / nr
      grid::grid.segments(x0 = grid::unit(0, "npc"), x1 = grid::unit(-1.5, "mm"), y0 = yy, y1 = yy,
                          gp = grid::gpar(col = "#111111", lwd = 1.4))
    }
    for (c_j in seq_len(nc)) {
      xx <- (c_j - 0.5) / nc
      grid::grid.segments(x0 = xx, x1 = xx, y0 = grid::unit(0, "npc"), y1 = grid::unit(-1.5, "mm"),
                          gp = grid::gpar(col = "#111111", lwd = 1.4))
    }
    # Exact 0.0000 pt body-centered top horizontal colorbar
    grid::pushViewport(grid::viewport(clip = "off"))
    bar_bot_y <- grid::unit(1, "npc") + grid::unit(3.8, "mm")
    ComplexHeatmap::draw(lgd, x = grid::unit(0.5, "npc"), y = bar_bot_y, just = c("center", "bottom"))
    grid::grid.text(
      cbar_title,
      x    = grid::unit(0.5, "npc") - grid::unit(bar_w_mm / 2 + 2.2, "mm"),
      y    = bar_bot_y + grid::unit(3.0 + bar_h_mm / 2, "mm"),
      just = c("right", "center"),
      gp   = grid::gpar(fontsize = 9.0, fontface = "bold", col = "#111111", fontfamily = "sans")
    )
    grid::popViewport()
  })
}

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white", type = "cairo")
draw_fn(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
draw_fn(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
draw_fn(); grDevices::dev.off()
