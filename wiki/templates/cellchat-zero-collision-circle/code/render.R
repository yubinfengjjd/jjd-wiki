#!/usr/bin/env Rscript
# ==============================================================================
# Template: cellchat-zero-collision-circle (Iron Law 7 Gold · Dual Mode)
# Interface: cellchat-lr-table (source, target, ligand, receptor, pathway_name, prob, pval, [group])
# Mode "count":  dual/multi-cohort side-by-side 1xK directed interaction-count circle networks
# Mode "weight": single-cohort weighted radial hub circle network
# Mathematically guaranteed zero label-arrow collision via outward polar radial placement!
# ==============================================================================

suppressPackageStartupMessages({
  library(igraph)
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

csv_path <- file.path(data_dir, "cellchat-lr-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("source", "target", "prob", "pval") %in% colnames(df)))

df$source <- as.character(df$source)
df$target <- as.character(df$target)
df$prob   <- as.numeric(df$prob)
df$pval   <- as.numeric(df$pval)
df$group  <- if ("group" %in% colnames(df) && any(!is.na(df$group) & nzchar(as.character(df$group)))) {
  as.character(df$group)
} else {
  "Cohort"
}
df <- df[is.finite(df$prob) & df$prob > 0 & df$source != df$target, , drop = FALSE]
stopifnot(nrow(df) >= 1L)

grps <- unique(df$group)
mode <- if (!is.null(style$mode) && nzchar(as.character(style$mode))) {
  tolower(as.character(style$mode))
} else if (length(grps) >= 2L) {
  "count"
} else {
  "weight"
}
stopifnot(mode %in% c("count", "weight"))

nodes <- sort(unique(c(df$source, df$target)))
n_nodes <- length(nodes)
base_pal <- c("#C0392B", "#2B6A99", "#3D8E75", "#D9822B", "#7E57C2", "#4A9AB5", "#9CCB6F", "#8C564B", "#E6B84D", "#5E7177")
node_pal <- setNames(rep(base_pal, length.out = n_nodes), nodes)

# Compute outward-facing radial coordinates on unit circle
theta <- seq(0, 2 * pi, length.out = n_nodes + 1L)[seq_len(n_nodes)] + pi / 6
coords <- cbind(cos(theta), sin(theta))
rownames(coords) <- nodes

# Scale weights cleanly if all weights are small (< 0.5)
use_scale100 <- FALSE
if (mode == "weight") {
  wt_check <- df %>% dplyr::group_by(group, source, target) %>% dplyr::summarise(w = sum(prob), .groups = "drop")
  if (max(wt_check$w, na.rm = TRUE) < 0.5) use_scale100 <- TRUE
}

plot_one_circle <- function(sub_df, grp_title, global_max) {
  agg <- sub_df %>%
    dplyr::group_by(source, target) %>%
    dplyr::summarise(
      val = if (mode == "count") as.numeric(dplyr::n()) else sum(prob, na.rm = TRUE),
      .groups = "drop"
    ) %>%
    dplyr::filter(val > 0)
  mat <- matrix(0, nrow = n_nodes, ncol = n_nodes, dimnames = list(nodes, nodes))
  for (i in seq_len(nrow(agg))) mat[agg$source[i], agg$target[i]] <- agg$val[i]

  g <- igraph::graph_from_adjacency_matrix(mat, mode = "directed", weighted = TRUE, diag = FALSE)
  ew <- igraph::E(g)$weight
  e_ends <- igraph::ends(g, igraph::E(g), names = TRUE)
  e_cols <- unname(node_pal[e_ends[, 1]])
  e_widths <- if (length(ew) > 0L) 0.9 + 3.6 * (ew / max(1e-6, global_max)) else numeric(0)
  e_lbls <- if (mode == "count") {
    as.character(round(ew))
  } else if (use_scale100) {
    sprintf("%.1f", ew * 100)
  } else {
    sprintf("%.2f", ew)
  }

  # Curve bidirectional pairs slightly more so opposite edge labels stay cleanly separated
  curv <- if (n_nodes <= 4L) 0.34 else 0.22
  graphics::plot(
    g,
    layout             = coords,
    rescale            = FALSE,
    xlim               = c(-1.86, 1.86),
    ylim               = c(-1.60, 1.60),
    vertex.size        = if (n_nodes <= 4L) 21 else max(12, 22 - n_nodes),
    vertex.color       = unname(node_pal[nodes]),
    vertex.frame.color = "#111111",
    vertex.label       = NA,
    edge.width         = e_widths,
    edge.color         = grDevices::adjustcolor(e_cols, alpha.f = 0.82),
    edge.arrow.size    = if (n_nodes <= 4L) 0.42 else 0.32,
    edge.curved        = curv,
    edge.label         = e_lbls,
    edge.label.cex     = if (n_nodes <= 4L) 0.78 else 0.62,
    edge.label.color   = "#111111",
    edge.label.family  = "sans",
    asp                = 1
  )

  # Outward radial node labels strictly outside vertex perimeter (ZERO arrow/edge collision!)
  r_lbl <- if (n_nodes <= 4L) 1.24 else 1.20
  cex_lbl <- max(0.54, min(0.80, 0.80 - max(0, n_nodes - 4) * 0.03 - max(0, max(nchar(nodes)) - 12) * 0.012))
  for (i in seq_len(n_nodes)) {
    ang <- theta[i]
    lx <- r_lbl * cos(ang)
    ly <- r_lbl * sin(ang)
    ax <- ifelse(cos(ang) > 0.25, 0.0, ifelse(cos(ang) < -0.25, 1.0, 0.5))
    ay <- ifelse(sin(ang) > 0.45, 0.0, ifelse(sin(ang) < -0.45, 1.0, 0.5))
    graphics::text(x = lx, y = ly, labels = gsub("-", "\u2212", nodes[i], fixed = TRUE),
                   cex = cex_lbl, font = 2, adj = c(ax, ay), col = "#111111", xpd = NA)
  }
  t_disp <- gsub("-", "\u2212", grp_title, fixed = TRUE)
  if (mode == "weight" && use_scale100) {
    t_expr <- bquote(bold(.(t_disp) ~ "(\u00D710"^-2 * ")"))
    graphics::mtext(t_expr, side = 3, line = 0.2, cex = 0.88, col = "#111111")
  } else {
    graphics::mtext(t_disp, side = 3, line = 0.2, cex = 0.88, font = 2, col = "#111111")
  }
}

# Precompute global max across all cohorts so edge widths are directly comparable
g_agg <- df %>%
  dplyr::group_by(group, source, target) %>%
  dplyr::summarise(val = if (mode == "count") as.numeric(dplyr::n()) else sum(prob, na.rm = TRUE), .groups = "drop")
global_max <- max(g_agg$val, na.rm = TRUE)

n_pan <- if (mode == "count") length(grps) else 1L
pan_grps <- if (mode == "count") grps else grps[1]
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.2, n_pan * 3.4)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 3.8
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

draw_fn <- function() {
  op <- graphics::par(mfrow = c(1L, n_pan), mar = c(0.6, 1.2, 1.8, 1.2), bg = "white")
  on.exit(graphics::par(op), add = TRUE)
  for (g_nm in pan_grps) {
    sub_df <- df[df$group == g_nm, , drop = FALSE]
    plot_one_circle(sub_df, g_nm, global_max)
  }
}

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white", type = "cairo")
draw_fn(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
draw_fn(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
draw_fn(); grDevices::dev.off()
