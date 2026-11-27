#!/usr/bin/env Rscript
# ==============================================================================
# Template: irgsea-activated-upset (Iron Law 7 Gold)
# Interface: render-cell-membership (cell, set, member in {0, 1})
# Native ComplexHeatmap::UpSet with colored left set-size bars + zebra dot matrix + top counts
# ==============================================================================

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(dplyr)
  library(tidyr)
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

csv_path <- file.path(data_dir, "render-cell-membership.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cell", "set", "member") %in% colnames(df)))
df$cell <- as.character(df$cell)
df$set  <- as.character(df$set)
df$member <- as.integer(df$member)
if (any(is.na(df$member)) || any(!(df$member %in% c(0L, 1L)))) {
  stop("render-cell-membership strictly requires member in {0, 1} without NA!")
}

set_ord <- if (!is.null(style$set_levels) && length(style$set_levels) > 0L) {
  unlist(style$set_levels)
} else {
  unique(df$set)
}

mat_df <- df %>%
  dplyr::group_by(cell, set) %>%
  dplyr::summarise(member = as.integer(max(member) > 0L), .groups = "drop") %>%
  tidyr::pivot_wider(names_from = set, values_from = member, values_fill = 0L)

for (s in set_ord) if (!(s %in% colnames(mat_df))) mat_df[[s]] <- 0L
bin_mat <- as.matrix(mat_df[, set_ord, drop = FALSE])
rownames(bin_mat) <- mat_df$cell

# Keep only rows with at least one set membership (handles all-zero sets gracefully!)
active_rows <- rowSums(bin_mat) > 0L
if (sum(active_rows) == 0L) {
  stop("No positive memberships (member == 1) found in render-cell-membership.csv")
}
bin_mat_act <- bin_mat[active_rows, , drop = FALSE]
cm <- ComplexHeatmap::make_comb_mat(bin_mat_act, mode = "distinct", remove_empty_comb_set = TRUE)
# Keep top 25 combinations by descending size
cs_all <- ComplexHeatmap::comb_size(cm)
ord_c  <- order(cs_all, decreasing = TRUE)
max_comb <- if (!is.null(style$max_combinations)) as.integer(style$max_combinations) else 25L
if (length(ord_c) > max_comb) ord_c <- ord_c[seq_len(max_comb)]
cm <- cm[, ord_c]

ss <- ComplexHeatmap::set_size(cm)
cs <- ComplexHeatmap::comb_size(cm)
sn <- ComplexHeatmap::set_name(cm)

# Unified npj Precision Oncology 8-lineage palette extended cleanly for arbitrary N sets
known_pal <- c(
  "T cell" = "#3E5A88", "B cell" = "#3D8E75", "Throcytes" = "#A62B35", "Fib" = "#9CCB6F",
  "NK cell" = "#70A6CE", "Plasma" = "#D9822B", "Myeloid" = "#C4503F", "Endo" = "#4A9AB5"
)
base_pal <- c("#3D8E75", "#4A9AB5", "#9CCB6F", "#C4503F", "#70A6CE", "#D9822B", "#3E5A88", "#A62B35",
              "#7E57C2", "#E6B84D", "#2C5282", "#88A0B8")
set_pal <- setNames(rep(base_pal, length.out = length(sn)), sn)
for (nm in intersect(names(known_pal), sn)) set_pal[[nm]] <- known_pal[[nm]]

n_sets <- length(sn)
n_comb <- length(cs)
max_set_ch <- max(nchar(sn))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(7.2, min(13.0, 2.8 + max_set_ch * 0.08 + n_comb * 0.24))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.8, min(8.0, 1.8 + n_sets * 0.30))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
lbl_fs <- max(6.8, min(8.6, 8.4 - max(0, max_set_ch - 14) * 0.09))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

top_ha <- ComplexHeatmap::HeatmapAnnotation(
  "Intersections" = ComplexHeatmap::anno_barplot(
    cs,
    ylim = c(0, max(cs) * 1.22),
    border = FALSE,
    gp = grid::gpar(fill = "white", col = "#111111", lwd = 0.85),
    height = grid::unit(2.6, "cm"),
    axis_param = list(gp = grid::gpar(fontsize = 7.4, col = "#111111"))
  ),
  annotation_name_side = "left",
  annotation_name_rot = 90,
  annotation_name_gp = grid::gpar(fontsize = 8.4, fontface = "bold", col = "#111111")
)

left_ha <- ComplexHeatmap::rowAnnotation(
  "Counts" = ComplexHeatmap::anno_barplot(
    ss,
    baseline = 0,
    axis_param = list(direction = "reverse", gp = grid::gpar(fontsize = 7.2, col = "#111111")),
    border = FALSE,
    gp = grid::gpar(fill = unname(set_pal[sn]), col = "#111111", lwd = 0.70),
    width = grid::unit(2.4, "cm")
  ),
  set_name = ComplexHeatmap::anno_text(
    sn,
    location = 0.5,
    just = "center",
    gp = grid::gpar(fontsize = lbl_fs, col = "#111111", fontfamily = "sans"),
    width = ComplexHeatmap::max_text_width(sn, gp = grid::gpar(fontsize = lbl_fs)) + grid::unit(4, "mm")
  ),
  annotation_name_side = "bottom",
  annotation_name_gp = grid::gpar(fontsize = 8.0, fontface = "bold", col = "#111111")
)

ht <- ComplexHeatmap::UpSet(
  cm,
  set_order = seq_len(n_sets),
  comb_order = seq_len(n_comb),
  pt_size = grid::unit(2.4, "mm"),
  lwd = 1.4,
  comb_col = "#111111",
  bg_col = c("#E8EEF3", "#FFFFFF"),
  bg_pt_col = "#B8C0C8",
  top_annotation = top_ha,
  left_annotation = left_ha,
  right_annotation = NULL,
  show_row_names = FALSE
)

draw_fn <- function() {
  ComplexHeatmap::draw(
    ht,
    column_title = title_txt,
    column_title_gp = grid::gpar(fontsize = 9.6, fontface = "bold", col = "#111111"),
    padding = grid::unit(c(6, 6, 8, 6), "mm")
  )
  ComplexHeatmap::decorate_annotation("Intersections", {
    grid::grid.text(
      as.character(cs),
      x = seq_along(cs),
      y = grid::unit(cs, "native") + grid::unit(1.8, "mm"),
      default.units = "native",
      just = "bottom",
      gp = grid::gpar(fontsize = 6.8, fontface = "bold", col = "#111111")
    )
  })
}

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white", type = "cairo")
draw_fn(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
draw_fn(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
draw_fn(); grDevices::dev.off()
