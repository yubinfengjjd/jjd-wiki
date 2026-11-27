#!/usr/bin/env Rscript
# ==============================================================================
# Template: irgsea-bidirectional-rra-bubble (Iron Law 7 Gold)
# Interface: pathway-score-table (entity_id, group[up/down], cell_type, pathway, padj)
# Features: left hierarchical dendrogram, dual Cluster + Direction top strips,
#           bidirectional red/blue bubbles, explicit grey 'x' for untested cells!
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(jsonlite)
  library(cowplot)
  library(patchwork)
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

csv_path <- file.path(data_dir, "pathway-score-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("group", "pathway") %in% colnames(df)))
df$cell_type <- if ("cell_type" %in% colnames(df)) as.character(df$cell_type) else as.character(df$entity_id)
df$direction <- tolower(as.character(df$group))
df$pathway   <- as.character(df$pathway)
df$pval      <- if ("padj" %in% colnames(df)) as.numeric(df$padj) else 1.0
df$pval[!is.finite(df$pval)] <- 1.0
df$pval <- pmax(df$pval, 1e-12)

dir_ord <- intersect(c("down", "up"), unique(df$direction))
if (length(dir_ord) == 0L) dir_ord <- unique(df$direction)
ct_ord <- if (!is.null(style$cell_types) && length(style$cell_types) > 0L) {
  unlist(style$cell_types)
} else {
  unique(df$cell_type)
}
pw_all <- unique(df$pathway)

# Complete Cartesian grid of pathway x cell_type x direction so untested cells are explicitly marked 'x'!
col_meta <- expand.grid(direction = dir_ord, cell_type = ct_ord, stringsAsFactors = FALSE)
col_meta$col_id <- paste(col_meta$cell_type, col_meta$direction, sep = "||")
col_meta$x_idx  <- seq_len(nrow(col_meta))

obs_agg <- df %>%
  dplyr::group_by(pathway, cell_type, direction) %>%
  dplyr::summarise(pval = min(pval, na.rm = TRUE), .groups = "drop") %>%
  dplyr::mutate(col_id = paste(cell_type, direction, sep = "||"), tested = TRUE)

# Hierarchical clustering of pathways by signed -log10(p)
if (length(pw_all) >= 3L) {
  mat_cl <- matrix(0.0, nrow = length(pw_all), ncol = nrow(col_meta), dimnames = list(pw_all, col_meta$col_id))
  for (k in seq_len(nrow(obs_agg))) {
    if (obs_agg$pathway[k] %in% pw_all && obs_agg$col_id[k] %in% col_meta$col_id) {
      sgn <- ifelse(obs_agg$direction[k] == "up", 1, -1)
      mat_cl[obs_agg$pathway[k], obs_agg$col_id[k]] <- sgn * min(12, -log10(obs_agg$pval[k]))
    }
  }
  hc <- stats::hclust(stats::dist(mat_cl), method = "complete")
  pw_ord <- pw_all[hc$order]
} else {
  hc <- NULL
  pw_ord <- pw_all
}

full_grid <- expand.grid(pathway = pw_ord, col_id = col_meta$col_id, stringsAsFactors = FALSE) %>%
  dplyr::left_join(col_meta, by = "col_id") %>%
  dplyr::left_join(obs_agg[, c("pathway", "col_id", "pval", "tested")], by = c("pathway", "col_id")) %>%
  dplyr::mutate(
    tested   = ifelse(is.na(tested), FALSE, TRUE),
    pathway  = factor(pathway, levels = pw_ord),
    y_idx    = as.numeric(pathway),
    sig_cat  = ifelse(!tested, "untested", ifelse(pval < 0.05, "significant", "no significant")),
    p_tier   = factor(
      ifelse(!tested, ">= 0.05",
      ifelse(pval < 1e-4, "< 0.0001",
      ifelse(pval < 1e-3, "< 0.001",
      ifelse(pval < 1e-2, "< 0.01",
      ifelse(pval < 0.05, "< 0.05", ">= 0.05"))))),
      levels = c(">= 0.05", "< 0.05", "< 0.01", "< 0.001", "< 0.0001")
    )
  )

# Palettes matching irGSEA.bubble gold aesthetic
base_ct_pal <- c("#3E5A88", "#9CCB6F", "#C4503F", "#4A9AB5", "#D9822B", "#7E57C2", "#3D8E75", "#A62B35")
ct_pal  <- setNames(rep(base_ct_pal, length.out = length(ct_ord)), ct_ord)
dir_pal <- c("down" = "#3B6BA5", "up" = "#DE2D26")
for (d_nm in setdiff(dir_ord, names(dir_pal))) dir_pal[[d_nm]] <- "#6C757D"

n_pw <- length(pw_ord)
n_col <- nrow(col_meta)
max_pw_ch <- max(nchar(pw_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(5.6, min(12.0, 2.8 + max_pw_ch * 0.075 + n_col * 0.19))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.2, min(10.5, 1.8 + n_pw * 0.21))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
pw_fs <- max(5.6, min(8.0, 7.6 - max(0, max_pw_ch - 18) * 0.07 - max(0, n_pw - 25) * 0.04))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

# Top dual annotation strips (Cluster + Direction)
top_df <- dplyr::bind_rows(
  data.frame(x = col_meta$x_idx, y = 2, fill = unname(ct_pal[col_meta$cell_type]), stringsAsFactors = FALSE),
  data.frame(x = col_meta$x_idx, y = 1, fill = unname(dir_pal[col_meta$direction]), stringsAsFactors = FALSE)
)
p_top <- ggplot2::ggplot(top_df, ggplot2::aes(x = x, y = y, fill = I(fill))) +
  ggplot2::geom_tile(width = 0.96, height = 0.82, colour = "white", linewidth = 0.25) +
  ggplot2::scale_x_continuous(limits = c(0.5, n_col + 0.5), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(breaks = c(1, 2), labels = c("Direction", "Cluster"), position = "right", expand = c(0.08, 0.08)) +
  ggplot2::labs(title = title_txt) +
  ggplot2::theme_void(base_size = 7.4, base_family = "sans") +
  ggplot2::theme(
    plot.title        = ggplot2::element_text(size = 8.8, face = "bold", colour = "#111111", hjust = 0.5, margin = ggplot2::margin(b = 3)),
    axis.text.y.right = ggplot2::element_text(size = 7.0, face = "bold", colour = "#111111", hjust = 0, margin = ggplot2::margin(l = 3)),
    plot.margin       = ggplot2::margin(4, 4, 1, 2)
  )

# Main bubble panel (tested dots + explicit grey 'x' for untested!)
tested_df   <- dplyr::filter(full_grid, tested)
untested_df <- dplyr::filter(full_grid, !tested)
p_main <- ggplot2::ggplot() +
  ggplot2::geom_point(
    data = tested_df,
    ggplot2::aes(x = x_idx, y = y_idx, colour = sig_cat, size = p_tier),
    shape = 16, alpha = 0.92
  ) +
  ggplot2::geom_point(
    data = untested_df,
    ggplot2::aes(x = x_idx, y = y_idx),
    shape = 4, colour = "#A8B0B8", size = 1.65, stroke = 0.55
  ) +
  ggplot2::scale_colour_manual(
    values = c("no significant" = "#6BBBC4", "significant" = "#F26B5B"),
    name = "RRA", drop = FALSE
  ) +
  ggplot2::scale_size_manual(
    values = c(">= 0.05" = 1.25, "< 0.05" = 2.0, "< 0.01" = 2.8, "< 0.001" = 3.6, "< 0.0001" = 4.3),
    name = "P Value", drop = FALSE
  ) +
  ggplot2::scale_x_continuous(limits = c(0.5, n_col + 0.5), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(breaks = seq_len(n_pw), labels = pw_ord, limits = c(0.4, n_pw + 0.6), expand = c(0, 0)) +
  ggplot2::theme_bw(base_size = 7.4, base_family = "sans") +
  ggplot2::theme(
    panel.grid       = ggplot2::element_line(colour = "#F0F2F5", linewidth = 0.30),
    panel.border     = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.65),
    axis.title       = ggplot2::element_blank(),
    axis.text.x      = ggplot2::element_blank(),
    axis.ticks.x     = ggplot2::element_blank(),
    axis.text.y      = ggplot2::element_text(size = pw_fs, colour = "#111111"),
    legend.position  = "none",
    plot.margin      = ggplot2::margin(1, 4, 4, 2)
  )

# Left dendrogram panel built directly from hclust coordinates (zero external ggdendro dependency!)
build_dendro_df <- function(hc_obj) {
  n_l <- length(hc_obj$order)
  pos_x <- integer(n_l); pos_x[hc_obj$order] <- seq_len(n_l)
  node_y <- numeric(n_l - 1); node_h <- hc_obj$height
  segs <- list()
  for (k in seq_len(n_l - 1)) {
    a <- hc_obj$merge[k, 1]; b <- hc_obj$merge[k, 2]; h <- node_h[k]
    ya <- if (a < 0) pos_x[-a] else node_y[a]; ha <- if (a < 0) 0 else node_h[a]
    yb <- if (b < 0) pos_x[-b] else node_y[b]; hb <- if (b < 0) 0 else node_h[b]
    node_y[k] <- (ya + yb) / 2
    segs[[length(segs) + 1]] <- data.frame(x = -ha, xend = -h, y = ya, yend = ya)
    segs[[length(segs) + 1]] <- data.frame(x = -hb, xend = -h, y = yb, yend = yb)
    segs[[length(segs) + 1]] <- data.frame(x = -h,  xend = -h, y = ya, yend = yb)
  }
  dplyr::bind_rows(segs)
}

if (!is.null(hc)) {
  seg_df <- build_dendro_df(hc)
  p_dend <- ggplot2::ggplot(seg_df, ggplot2::aes(x = x, y = y, xend = xend, yend = yend)) +
    ggplot2::geom_segment(colour = "#111111", linewidth = 0.45) +
    ggplot2::scale_y_continuous(limits = c(0.4, n_pw + 0.6), expand = c(0, 0)) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.margin = ggplot2::margin(1, 0, 4, 4))
} else {
  p_dend <- patchwork::plot_spacer()
}

# Compact right legend column (Cluster, Direction, RRA, P Value, plus pure-black 'x untested')
leg_items <- list()
yy <- 100
add_hdr <- function(txt) {
  yy <<- yy - 3.6
  leg_items[[length(leg_items) + 1]] <<- data.frame(y = yy, kind = "hdr", lbl = txt, col = NA, sz = NA, pch = NA, stringsAsFactors = FALSE)
}
add_row <- function(kind, lbl, col, sz = 2.4, pch = 16) {
  yy <<- yy - 2.9
  leg_items[[length(leg_items) + 1]] <<- data.frame(y = yy, kind = kind, lbl = lbl, col = col, sz = sz, pch = pch, stringsAsFactors = FALSE)
}
add_hdr("Cluster")
for (ct in ct_ord) add_row("sq", ct, ct_pal[[ct]])
yy <- yy - 1.5
add_hdr("Direction")
for (dn in dir_ord) add_row("sq", dn, dir_pal[[dn]])
yy <- yy - 1.5
add_hdr("RRA")
add_row("pt", "no significant", "#6BBBC4", 2.1, 16)
add_row("pt", "significant",    "#F26B5B", 2.1, 16)
add_row("pt", "untested / no RRA", "#A8B0B8", 1.9, 4)
yy <- yy - 1.5
add_hdr("P Value")
p_sz_map <- c(">= 0.05" = 1.25, "< 0.05" = 1.9, "< 0.01" = 2.6, "< 0.001" = 3.2, "< 0.0001" = 3.8)
for (pn in names(p_sz_map)) add_row("pt", pn, "#111111", p_sz_map[[pn]], 16)

ldf <- dplyr::bind_rows(leg_items)
p_leg <- ggplot2::ggplot(ldf, ggplot2::aes(y = y)) +
  ggplot2::geom_text(data = dplyr::filter(ldf, kind == "hdr"), ggplot2::aes(x = 0.02, label = lbl),
                     hjust = 0, size = 2.45, fontface = "bold", colour = "#111111") +
  ggplot2::geom_tile(data = dplyr::filter(ldf, kind == "sq"), ggplot2::aes(x = 0.12, fill = I(col)),
                     width = 0.15, height = 2.1, colour = "#222222", linewidth = 0.25) +
  ggplot2::geom_point(data = dplyr::filter(ldf, kind == "pt"), ggplot2::aes(x = 0.12, colour = I(col), size = I(sz), shape = I(pch)), stroke = 0.6) +
  ggplot2::geom_text(data = dplyr::filter(ldf, kind != "hdr"), ggplot2::aes(x = 0.26, label = lbl),
                     hjust = 0, size = 2.15, colour = "#111111") +
  ggplot2::coord_cartesian(xlim = c(0, 1.55), ylim = c(min(ldf$y) - 2, 100), clip = "off") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(4, 6, 4, 2))

# Align p_top and p_main strictly on left/right axes so Cluster/Direction strips sit 100% flush above columns!
p_mid <- cowplot::plot_grid(p_top, p_main, ncol = 1, align = "v", axis = "lr", rel_heights = c(0.11, 0.89))
p_dend_col <- cowplot::plot_grid(NULL, p_dend, ncol = 1, rel_heights = c(0.11, 0.89))
p_final <- cowplot::plot_grid(p_dend_col, p_mid, p_leg, nrow = 1, rel_widths = c(0.09, 0.67, 0.24))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
