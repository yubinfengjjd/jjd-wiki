#!/usr/bin/env Rscript
# ==============================================================================
# Template: circlize-quarterarc-multitrack-roe (Iron Law 7/12 Gold · Pure Canvas)
# Interface: cell-proportion-stats (sample_id, group, cell_type, count, proportion, roe_value)
# Native circlize quarter-arc/horseshoe shared-scale multi-track radial comparison
# ==============================================================================

suppressPackageStartupMessages({
  library(circlize)
  library(dplyr)
  library(readr)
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

csv_path <- file.path(data_dir, "cell-proportion-stats.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
req_cols <- c("sample_id", "group", "cell_type", "count", "proportion")
if (!all(req_cols %in% colnames(df))) {
  stop("Missing required columns in cell-proportion-stats.csv: ", paste(setdiff(req_cols, colnames(df)), collapse = ", "))
}
if (nrow(df) == 0L) stop("Input cell-proportion-stats.csv has 0 rows.")

val_col <- if (!is.null(style$value_col)) as.character(style$value_col) else "roe_value"
if (!(val_col %in% colnames(df))) {
  if ("proportion" %in% colnames(df)) val_col <- "proportion" else stop("Value column missing: ", val_col)
}
df$group     <- as.character(df$group)
df$cell_type <- as.character(df$cell_type)
df$val_num   <- as.numeric(df[[val_col]])
df <- df[is.finite(df$val_num) & !is.na(df$group) & !is.na(df$cell_type), , drop = FALSE]
if (nrow(df) == 0L) stop("No finite rows remain after filtering.")

agg <- df %>%
  dplyr::group_by(group, cell_type) %>%
  dplyr::summarise(val = mean(val_num, na.rm = TRUE), .groups = "drop")

groups <- unique(agg$group)
tracks <- unique(agg$cell_type)
ng <- length(groups)
nt <- length(tracks)
if (ng < 2L) stop("At least 2 groups are required for radial arc comparison.")
if (nt < 1L) stop("At least 1 track (cell_type) is required.")

# Complete group x cell_type grid (missing group-track cell explicitly filled with 0.0)
mat <- matrix(0.0, nrow = nt, ncol = ng, dimnames = list(tracks, groups))
for (i in seq_len(nrow(agg))) {
  mat[agg$cell_type[i], agg$group[i]] <- agg$val[i]
}

obs_max <- max(mat, na.rm = TRUE)
if (!is.finite(obs_max) || obs_max <= 0) obs_max <- 1.0
ymax_common <- if (!is.null(style$shared_ylim_max)) as.numeric(style$shared_ylim_max) else {
  pretty_top <- max(pretty(c(0, obs_max * 1.08), n = 3))
  max(pretty_top, obs_max * 1.08)
}
y_ticks  <- pretty(c(0, ymax_common), n = 3)
y_ticks  <- y_ticks[y_ticks >= 0 & y_ticks <= ymax_common]
if (length(y_ticks) < 2L) y_ticks <- c(0, round(ymax_common, 2))
y_labels <- format(y_ticks, trim = TRUE, scientific = FALSE)

gpal <- unlist(style$group_palette)
if (length(gpal) < ng) gpal <- grDevices::colorRampPalette(c("#F0B9B3", "#6F8EC0", "#B6CE82", "#5D9E6C", "#D97C42"))(ng)
gcols <- gpal[seq_len(ng)]

tpal <- unlist(style$track_line_palette)
if (length(tpal) < nt) tpal <- grDevices::colorRampPalette(c("#C8A94E", "#5D9E6C", "#6B98C4", "#AD3B46"))(nt)
tmodes <- unlist(style$track_modes)
if (length(tmodes) == 0L) tmodes <- c("line", "bar")

arc_span <- if (!is.null(style$arc_span_deg)) as.numeric(style$arc_span_deg) else 90
arc_span <- max(60, min(240, arc_span))
font_fam <- if (!is.null(style$font_family)) as.character(style$font_family) else "sans"
cap_txt  <- if (!is.null(style$scale_caption)) as.character(style$scale_caption) else "Common R(o/e) radial scale"
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else ""

x_pos <- seq_len(ng)
tr_h  <- min(0.24, max(0.10, 0.72 / max(nt, 1L)))
max_tlen <- max(nchar(tracks))
max_glen <- max(nchar(groups))
xlim_canvas <- if (arc_span <= 110) c(-1.14, 0.44 + min(0.42, max_tlen * 0.015)) else c(-1.18, 1.18)
ylim_canvas <- if (arc_span <= 110) c(-0.28, 1.16) else c(-0.32, 1.18)

draw_circ <- function() {
  op <- graphics::par(mar = c(0.2, 0.2, if (nzchar(title_txt)) 1.4 else 0.25, 0.2), family = font_fam)
  on.exit({ circlize::circos.clear(); graphics::par(op) }, add = TRUE)
  circlize::circos.clear()
  circlize::circos.par(
    start.degree = 180,
    clock.wise = TRUE,
    canvas.xlim = xlim_canvas,
    canvas.ylim = ylim_canvas,
    cell.padding = c(0.03, 0.04, 0.03, 0.04),
    track.margin = c(0.018, 0.018),
    gap.after = 360 - arc_span
  )
  circlize::circos.initialize(factors = factor("S1"), xlim = c(0.4, ng + 0.6))

  grp_cex <- max(0.55, min(0.84, 0.88 - max(0, max_glen - 8) * 0.018))
  trk_cex <- max(0.52, min(0.76, 0.78 - max(0, max_tlen - 12) * 0.012))

  for (ti in seq_len(nt)) {
    vals <- as.numeric(mat[ti, ])
    mode_i <- tmodes[((ti - 1L) %% length(tmodes)) + 1L]
    lcol_i <- tpal[ti]
    tlabel <- tracks[ti]
    circlize::circos.track(
      ylim = c(0, ymax_common),
      track.height = tr_h,
      bg.border = "#222222",
      bg.lwd = 0.80,
      panel.fun = function(x, y) {
        if (identical(mode_i, "bar")) {
          circlize::circos.rect(x_pos - 0.24, 0, x_pos + 0.24, vals,
                                col = gcols, border = "#222222", lwd = 0.55)
        } else {
          circlize::circos.lines(x_pos, vals, col = lcol_i, lwd = 2.0)
          circlize::circos.points(x_pos, vals, pch = 21, cex = 1.05, bg = gcols, col = "#222222")
        }
        if (ti == 1L) {
          for (gi in seq_len(ng)) {
            circlize::circos.text(
              x_pos[gi], ymax_common * 1.38, groups[gi],
              facing = "bending.inside", niceFacing = TRUE,
              cex = grp_cex, font = 2, col = "#111111"
            )
          }
        }
        circlize::circos.text(
          ng + 0.72, ymax_common * 0.50, tlabel,
          facing = "downward", adj = c(0, 0.5),
          cex = trk_cex, font = 2, col = "#111111"
        )
        circlize::circos.yaxis(
          side = "left", at = y_ticks, labels = y_labels,
          labels.cex = 0.54, labels.font = 2, col = "#111111", lwd = 0.70,
          tick.length = circlize::convert_x(1.2, "mm")
        )
      }
    )
  }
  graphics::text(-0.55, -0.19, cap_txt, cex = 0.74, font = 2, col = "#111111")
  if (nzchar(title_txt)) graphics::title(main = title_txt, cex.main = 0.95, font.main = 2)
}

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 4.6
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 3.8
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white")
draw_circ(); grDevices::dev.off()

grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
draw_circ(); grDevices::dev.off()

grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
draw_circ(); grDevices::dev.off()
