#!/usr/bin/env Rscript
# ==============================================================================
# Template: monocle2-ddrtree-pseudotime-ridges (Iron Law 7 Gold)
# Interface: pseudotime-trajectory-table (cell_id, pseudotime, branch_state, [cluster], [comp_1, comp_2])
# Top: tidydr short-L-axis DDRTree pseudotime trajectory + MST backbone + branch nodes
# Bottom: ggridges pseudotime density ridges across subtypes/states
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(tidydr)
  library(ggridges)
  library(igraph)
  library(dplyr)
  library(readr)
  library(jsonlite)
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

csv_path <- file.path(data_dir, "pseudotime-trajectory-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cell_id", "pseudotime", "branch_state") %in% colnames(df)))
df$cell_id      <- as.character(df$cell_id)
df$pseudotime   <- as.numeric(df$pseudotime)
df$branch_state <- as.character(df$branch_state)
df$subtype      <- if ("cluster" %in% colnames(df) && any(!is.na(df$cluster) & nzchar(as.character(df$cluster)))) {
  as.character(df$cluster)
} else {
  df$branch_state
}
df <- df[is.finite(df$pseudotime), , drop = FALSE]
stopifnot(nrow(df) >= 10L)

# Coordinates: use comp_1/comp_2 if provided, else derive deterministic 2D branched layout from pseudotime + branch_state
if (all(c("comp_1", "comp_2") %in% colnames(df)) && all(is.finite(as.numeric(df$comp_1))) && all(is.finite(as.numeric(df$comp_2)))) {
  df$x <- as.numeric(df$comp_1)
  df$y <- as.numeric(df$comp_2)
} else {
  set.seed(42L)
  st_u <- unique(df$branch_state)
  angles <- seq(-pi / 3, pi / 3, length.out = max(2L, length(st_u)))
  st_ang <- setNames(angles[seq_along(st_u)], st_u)
  pt_norm <- (df$pseudotime - min(df$pseudotime)) / max(1e-6, diff(range(df$pseudotime)))
  ang_v <- unname(st_ang[df$branch_state])
  df$x <- pt_norm * 10 * cos(ang_v) + stats::rnorm(nrow(df), 0, 0.25)
  df$y <- pt_norm * 10 * sin(ang_v) + stats::rnorm(nrow(df), 0, 0.25)
}

# Build smooth MST trajectory backbone over k-means / pseudotime-binned state centroids
build_mst <- function(d) {
  pts <- d %>%
    dplyr::group_by(branch_state) %>%
    dplyr::mutate(bin = cut(pseudotime, breaks = min(5L, max(2L, floor(dplyr::n() / 12))), labels = FALSE, include.lowest = TRUE)) %>%
    dplyr::group_by(branch_state, bin) %>%
    dplyr::summarise(mx = mean(x), my = mean(y), mpt = mean(pseudotime), .groups = "drop")
  if (nrow(pts) < 3L) return(list(edges = data.frame(), branches = data.frame()))
  dm <- as.matrix(stats::dist(pts[, c("mx", "my")]))
  g  <- igraph::graph_from_adjacency_matrix(dm, mode = "undirected", weighted = TRUE)
  mst_g <- igraph::mst(g)
  el <- igraph::as_edgelist(mst_g, names = FALSE)
  edges <- data.frame(
    x0 = pts$mx[el[, 1]], y0 = pts$my[el[, 1]],
    x1 = pts$mx[el[, 2]], y1 = pts$my[el[, 2]]
  )
  deg <- igraph::degree(mst_g)
  b_idx <- which(deg >= 3L)
  if (length(b_idx) > 0L) {
    b_idx <- b_idx[order(pts$mpt[b_idx])]
    branches <- data.frame(x = pts$mx[b_idx], y = pts$my[b_idx], num = seq_along(b_idx))
  } else {
    branches <- data.frame()
  }
  list(edges = edges, branches = branches)
}
mst_res <- build_mst(df)

# Order ridge subtypes by median pseudotime ascending (root at bottom)
sub_ord <- df %>%
  dplyr::group_by(subtype) %>%
  dplyr::summarise(m = stats::median(pseudotime, na.rm = TRUE), .groups = "drop") %>%
  dplyr::arrange(m) %>%
  dplyr::pull(subtype)
df$subtype_f <- factor(df$subtype, levels = sub_ord)

make_sup_expr <- function(nms) {
  out <- vector("list", length(nms))
  for (i in seq_along(nms)) {
    nm <- nms[i]
    if (grepl("\\+", nm)) {
      parts <- strsplit(nm, "\\+", fixed = FALSE)[[1]]
      p1 <- parts[1]
      p2 <- if (length(parts) >= 2) trimws(paste(parts[-1], collapse = "+")) else ""
      txt <- if (nzchar(p2)) sprintf('"%s"^"+"*" %s"', p1, p2) else sprintf('"%s"^"+"', p1)
      out[[i]] <- parse(text = txt)[[1]]
    } else {
      out[[i]] <- parse(text = sprintf('"%s"', gsub('"', "'", nm, fixed = TRUE)))[[1]]
    }
  }
  as.expression(out)
}

base_pal <- c("#4C78A8", "#59A17A", "#B2DB87", "#E5854B", "#C75240", "#8C6BB1", "#4A9AB5", "#D9A84E")
sub_pal  <- setNames(rep(base_pal, length.out = length(sub_ord)), sub_ord)
y_expr   <- make_sup_expr(sub_ord)

n_sub <- length(sub_ord)
max_ch <- max(nchar(sub_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.2, min(7.5, 3.4 + max_ch * 0.06))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.6, min(8.2, 3.2 + n_sub * 0.28))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL

p_top <- ggplot2::ggplot(df, ggplot2::aes(x = x, y = y, colour = pseudotime)) +
  ggplot2::geom_point(size = 0.85, shape = 16, alpha = 0.88) +
  { if (nrow(mst_res$edges) > 0L) ggplot2::geom_segment(
      data = mst_res$edges, ggplot2::aes(x = x0, y = y0, xend = x1, yend = y1),
      inherit.aes = FALSE, colour = "#111111", linewidth = 0.72
    ) else NULL } +
  { if (nrow(mst_res$branches) > 0L) list(
      ggplot2::geom_point(data = mst_res$branches, ggplot2::aes(x = x, y = y),
                          inherit.aes = FALSE, shape = 21, fill = "#111111", colour = "white", size = 4.6, stroke = 0.5),
      ggplot2::geom_text(data = mst_res$branches, ggplot2::aes(x = x, y = y, label = num),
                         inherit.aes = FALSE, colour = "white", size = 2.6, fontface = "bold")
    ) else NULL } +
  ggplot2::scale_colour_gradientn(
    colors = c("#102B4E", "#24578A", "#4690C2", "#8ECAE6"),
    name = "Pseudotime"
  ) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(
    barwidth = grid::unit(0.24, "cm"), barheight = grid::unit(1.5, "cm"),
    frame.colour = "#111111", frame.linewidth = 0.45
  )) +
  ggplot2::labs(title = title_txt, x = "Component 1", y = "Component 2") +
  tidydr::theme_dr(
    xlength = 0.25, ylength = 0.25,
    arrow = grid::arrow(length = grid::unit(0.06, "inches"), type = "closed")
  ) +
  ggplot2::theme(
    panel.grid       = ggplot2::element_blank(),
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.title       = ggplot2::element_text(size = 9.2, face = "bold", colour = "#111111", hjust = 0.5),
    axis.title       = ggplot2::element_text(size = 7.4, colour = "#111111"),
    legend.position  = "left",
    legend.title     = ggplot2::element_text(size = 7.0, face = "bold", colour = "#111111"),
    legend.text      = ggplot2::element_text(size = 6.4, colour = "#111111"),
    plot.margin      = ggplot2::margin(6, 6, 2, 4)
  )

p_bot <- ggplot2::ggplot(df, ggplot2::aes(x = pseudotime, y = subtype_f, fill = subtype_f)) +
  ggridges::geom_density_ridges(scale = 1.45, alpha = 0.90, colour = "#111111", linewidth = 0.40) +
  ggplot2::scale_fill_manual(values = sub_pal) +
  ggplot2::scale_y_discrete(labels = y_expr) +
  ggplot2::labs(x = "Pseudotime", y = NULL) +
  ggplot2::theme_classic(base_size = 7.8, base_family = "sans") +
  ggplot2::theme(
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line        = ggplot2::element_line(colour = "#111111", linewidth = 0.60),
    axis.ticks       = ggplot2::element_line(colour = "#111111", linewidth = 0.50),
    legend.position  = "none",
    axis.text.y      = ggplot2::element_text(size = max(6.4, min(7.8, 7.6 - max(0, max_ch - 14) * 0.08)), colour = "#111111"),
    axis.text.x      = ggplot2::element_text(size = 7.2, colour = "#111111"),
    axis.title.x     = ggplot2::element_text(size = 8.0, face = "bold", colour = "#111111"),
    plot.margin      = ggplot2::margin(2, 8, 6, 4)
  )

p_final <- (p_top / p_bot) + patchwork::plot_layout(heights = c(0.54, 0.46))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
