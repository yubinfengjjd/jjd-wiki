#!/usr/bin/env Rscript
# ==============================================================================
# Template: irgsea-activated-upset (Iron Law 7 Gold)
# Interface: render-cell-membership (cell, set, member in {0, 1})
# irGSEA::irGSEA.upset visual grammar: reversed colored left Counts bars +
# centered lineage names + zebra dot-connection matrix + top Intersections bars.
# Handles arbitrary N sets including zero-member sets & ultra-long names cleanly!
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(jsonlite)
  library(patchwork)
  library(scales)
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
df$cell   <- as.character(df$cell)
df$set    <- as.character(df$set)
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
storage.mode(bin_mat) <- "integer"

# Exact set sizes (preserves 0-member sets cleanly!)
set_sizes <- colSums(bin_mat)
n_sets <- length(set_ord)

# Compute distinct intersections strictly for cells belonging to >= 1 set
active_idx <- which(rowSums(bin_mat) > 0L)
if (length(active_idx) == 0L) {
  stop("No positive memberships (member == 1) found in render-cell-membership.csv")
}
act_mat <- bin_mat[active_idx, , drop = FALSE]
sigs <- apply(act_mat, 1, paste, collapse = "")
sig_tbl <- sort(table(sigs), decreasing = TRUE)
max_comb <- if (!is.null(style$max_combinations)) as.integer(style$max_combinations) else 25L
if (length(sig_tbl) > max_comb) sig_tbl <- sig_tbl[seq_len(max_comb)]

n_comb <- length(sig_tbl)
comb_df <- data.frame(
  x_idx = seq_len(n_comb),
  sig   = names(sig_tbl),
  cnt   = as.integer(sig_tbl),
  stringsAsFactors = FALSE
)

# Row positions: top row = n_sets, bottom row = 1 (matches set_ord top-to-bottom)
y_map <- setNames(rev(seq_len(n_sets)), set_ord)
set_df <- data.frame(
  set   = set_ord,
  y_idx = unname(y_map[set_ord]),
  cnt   = as.integer(set_sizes[set_ord]),
  stringsAsFactors = FALSE
)

# Unified npj Precision Oncology 8-lineage palette extended cleanly for arbitrary N sets
known_pal <- c(
  "T cell" = "#3E5A88", "B cell" = "#3D8E75", "Throcytes" = "#A62B35", "Fib" = "#9CCB6F",
  "NK cell" = "#70A6CE", "Plasma" = "#D9822B", "Myeloid" = "#C4503F", "Endo" = "#4A9AB5"
)
base_pal <- c("#3D8E75", "#4A9AB5", "#9CCB6F", "#C4503F", "#70A6CE", "#D9822B", "#3E5A88", "#A62B35",
              "#7E57C2", "#E6B84D", "#2C5282", "#88A0B8")
set_pal <- setNames(rep(base_pal, length.out = n_sets), set_ord)
for (nm in intersect(names(known_pal), set_ord)) set_pal[[nm]] <- known_pal[[nm]]
set_df$fill_col <- unname(set_pal[set_df$set])

# Build dot-matrix grid & vertical connection segments
dot_rows <- list()
seg_rows <- list()
for (ci in seq_len(n_comb)) {
  bits <- as.integer(strsplit(comb_df$sig[ci], "", fixed = TRUE)[[1]])
  for (si in seq_len(n_sets)) {
    dot_rows[[length(dot_rows) + 1L]] <- data.frame(x_idx = ci, y_idx = y_map[set_ord[si]], active = (bits[si] == 1L))
  }
  act_ys <- y_map[set_ord[bits == 1L]]
  if (length(act_ys) >= 2L) {
    seg_rows[[length(seg_rows) + 1L]] <- data.frame(x_idx = ci, ymin = min(act_ys), ymax = max(act_ys))
  }
}
dot_df <- dplyr::bind_rows(dot_rows)
seg_df <- if (length(seg_rows) > 0L) dplyr::bind_rows(seg_rows) else data.frame(x_idx = numeric(0), ymin = numeric(0), ymax = numeric(0))
zebra_df <- data.frame(y_idx = seq_len(n_sets), stripe = rep(c("#E8EEF3", "#FFFFFF"), length.out = n_sets), stringsAsFactors = FALSE)

max_set_ch <- max(nchar(set_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(7.4, min(13.5, 3.2 + max_set_ch * 0.085 + n_comb * 0.24))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.0, min(8.2, 1.9 + n_sets * 0.30))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
lbl_fs <- max(6.4, min(8.6, 8.4 - max(0, max_set_ch - 14) * 0.09))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

# Top panel: Intersections vertical bars with exact counts
p_top <- ggplot2::ggplot(comb_df, ggplot2::aes(x = x_idx, y = cnt)) +
  ggplot2::geom_col(width = 0.62, fill = "white", colour = "#111111", linewidth = 0.60) +
  ggplot2::geom_text(ggplot2::aes(label = cnt), vjust = -0.35, size = 2.35, fontface = "bold", colour = "#111111") +
  ggplot2::scale_x_continuous(limits = c(0.4, n_comb + 0.6), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0, max(comb_df$cnt) * 1.24), breaks = scales::pretty_breaks(n = 4), expand = c(0, 0)) +
  ggplot2::labs(title = title_txt, x = NULL, y = "Intersections") +
  ggplot2::theme_classic(base_size = 8.0, base_family = "sans") +
  ggplot2::theme(
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line.x      = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
    axis.line.y      = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
    axis.ticks.x     = ggplot2::element_blank(),
    axis.text.x      = ggplot2::element_blank(),
    axis.text.y      = ggplot2::element_text(size = 7.4, colour = "#111111"),
    axis.title.y     = ggplot2::element_text(size = 8.4, face = "bold", colour = "#111111"),
    plot.title       = ggplot2::element_text(size = 9.4, face = "bold", colour = "#111111", hjust = 0.5, margin = ggplot2::margin(b = 4)),
    plot.margin      = ggplot2::margin(6, 6, 2, 2)
  )

# Bottom-left panel: Reversed colored horizontal set-size bars ("Counts") using explicit geom_rect
max_ss <- max(1L, max(set_df$cnt))
p_left <- ggplot2::ggplot(set_df) +
  ggplot2::geom_rect(
    ggplot2::aes(xmin = 0, xmax = cnt, ymin = y_idx - 0.34, ymax = y_idx + 0.34, fill = I(fill_col)),
    colour = "#111111", linewidth = 0.50
  ) +
  ggplot2::scale_x_reverse(limits = c(max_ss * 1.14, 0), breaks = scales::pretty_breaks(n = 3), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0.45, n_sets + 0.55), breaks = set_df$y_idx, labels = set_df$set, position = "right", expand = c(0, 0)) +
  ggplot2::labs(x = "Counts", y = NULL) +
  ggplot2::theme_classic(base_size = 8.0, base_family = "sans") +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line.y       = ggplot2::element_blank(),
    axis.ticks.y      = ggplot2::element_blank(),
    axis.line.x       = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
    axis.ticks.x      = ggplot2::element_line(colour = "#111111", linewidth = 0.50),
    axis.text.x       = ggplot2::element_text(size = 7.2, colour = "#111111"),
    axis.title.x      = ggplot2::element_text(size = 8.2, face = "bold", colour = "#111111"),
    axis.text.y.right = ggplot2::element_text(size = lbl_fs, colour = "#111111", hjust = 0.5, margin = ggplot2::margin(l = 4, r = 4)),
    plot.margin       = ggplot2::margin(2, 2, 6, 6)
  )

# Bottom-right panel: Zebra-striped dot-connection matrix
p_mat <- ggplot2::ggplot() +
  ggplot2::geom_rect(
    data = zebra_df,
    ggplot2::aes(xmin = 0.4, xmax = n_comb + 0.6, ymin = y_idx - 0.48, ymax = y_idx + 0.48, fill = I(stripe))
  ) +
  { if (nrow(seg_df) > 0L) ggplot2::geom_segment(
      data = seg_df, ggplot2::aes(x = x_idx, xend = x_idx, y = ymin, yend = ymax),
      colour = "#111111", linewidth = 0.95
    ) else NULL } +
  ggplot2::geom_point(
    data = dplyr::filter(dot_df, !active),
    ggplot2::aes(x = x_idx, y = y_idx),
    colour = "#B8C0C8", size = 2.0, shape = 16
  ) +
  ggplot2::geom_point(
    data = dplyr::filter(dot_df, active),
    ggplot2::aes(x = x_idx, y = y_idx),
    colour = "#111111", size = 2.4, shape = 16
  ) +
  ggplot2::scale_x_continuous(limits = c(0.4, n_comb + 0.6), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0.45, n_sets + 0.55), expand = c(0, 0)) +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(2, 6, 6, 2))

left_w <- max(0.24, min(0.44, 0.22 + max_set_ch * 0.008))
p_final <- (patchwork::plot_spacer() | p_top) / (p_left | p_mat) +
  patchwork::plot_layout(heights = c(0.44, 0.56), widths = c(left_w, 1 - left_w))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
