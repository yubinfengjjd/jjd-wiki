#!/usr/bin/env Rscript
# Template: cellchat-dense-fanspread-circle (Iron Law 7/8 Gold)
# Interface: cellchat-lr-table.csv (source, target, ligand, receptor, pathway_name, prob, pval)
# High-density circular directed CellChat network (tested up to 50+ nodes / 200+ edges):
#   - Radial zero-collision exterior node labels
#   - Symmetric normal-offset reciprocal-edge separation
#   - Fan-spread staggered-tier arrowheads at high in-degree receiver nodes!

suppressPackageStartupMessages({
  library(ggplot2)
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

csv_path <- file.path(data_dir, "cellchat-lr-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("source", "target", "prob") %in% colnames(df)))
df$source <- as.character(df$source); df$target <- as.character(df$target); df$prob <- as.numeric(df$prob)
df <- df[is.finite(df$prob) & df$prob > 0, , drop = FALSE]

edges <- df %>%
  dplyr::group_by(source, target) %>%
  dplyr::summarise(weight = sum(prob, na.rm = TRUE), .groups = "drop")

nodes <- sort(unique(c(edges$source, edges$target)))
n_nodes <- length(nodes)
theta <- seq(0, 2 * pi, length.out = n_nodes + 1)[seq_len(n_nodes)]
R <- 1.0
ndf <- data.frame(
  node = nodes,
  theta = theta,
  x = R * cos(theta),
  y = R * sin(theta),
  deg = theta * 180 / pi,
  stringsAsFactors = FALSE
)
ndf$hjust <- ifelse(ndf$deg > 90 & ndf$deg < 270, 1, 0)
ndf$rot   <- ifelse(ndf$deg > 90 & ndf$deg < 270, ndf$deg - 180, ndf$deg)
ndf$lx    <- (R + 0.085) * cos(ndf$theta)
ndf$ly    <- (R + 0.085) * sin(ndf$theta)

pal_base <- c("#E64B35","#4DBBD5","#00A087","#3C5488","#F39B7F","#8491B4","#91D1C2","#DC0000","#7E6148","#B09C85","#66A61E","#E7298A","#7570B3","#D95F02","#1F78B4","#33A02C")
ndf$col <- rep_len(pal_base, n_nodes)
col_map <- setNames(ndf$col, ndf$node)
xy_map  <- setNames(seq_len(n_nodes), ndf$node)

# Fan-spread staggered-tier arrowhead offsets for dense receivers + reciprocal-edge normal offset
edges$is_self <- edges$source == edges$target
non_self <- edges[!edges$is_self, , drop = FALSE]
pair_keys <- paste0(non_self$source, "||", non_self$target)
rev_keys  <- paste0(non_self$target, "||", non_self$source)
non_self$is_recip <- rev_keys %in% pair_keys

# Compute per-receiver fan-spread rank for incoming edges
non_self <- non_self %>%
  dplyr::mutate(src_ang = ndf$theta[xy_map[source]], dst_ang = ndf$theta[xy_map[target]]) %>%
  dplyr::group_by(target) %>%
  dplyr::arrange(src_ang) %>%
  dplyr::mutate(in_rank = dplyr::row_number(), in_deg = dplyr::n()) %>%
  dplyr::ungroup()

w_max <- max(non_self$weight, 1e-6)
curve_pts <- list()
for (k in seq_len(nrow(non_self))) {
  s_i <- xy_map[non_self$source[k]]; t_i <- xy_map[non_self$target[k]]
  x0 <- ndf$x[s_i]; y0 <- ndf$y[s_i]
  tx <- ndf$x[t_i]; ty <- ndf$y[t_i]
  # Fan-spread angular offset + staggered radial pullback tier for dense receivers (in_deg >= 5)
  in_d <- non_self$in_deg[k]; in_r <- non_self$in_rank[k]
  fan_span <- if (in_d >= 5L) min(0.28, 0.025 * in_d) else 0.04
  ang_off <- if (in_d > 1L) ((in_r - 1) / (in_d - 1) - 0.5) * fan_span else 0.0
  tier_r <- if (in_d >= 6L) c(0.065, 0.115, 0.165)[((in_r - 1L) %% 3L) + 1L] else 0.065
  t_ang <- ndf$theta[t_i] + ang_off
  x1 <- (R - tier_r) * cos(t_ang); y1 <- (R - tier_r) * sin(t_ang)

  # Quadratic Bezier pulled toward origin + symmetric normal offset for reciprocal pairs
  mx <- 0.25 * (x0 + x1); my <- 0.25 * (y0 + y1)
  if (isTRUE(non_self$is_recip[k])) {
    dx <- x1 - x0; dy <- y1 - y0; dlen <- max(sqrt(dx^2 + dy^2), 1e-6)
    mx <- mx - 0.11 * (dy / dlen); my <- my + 0.11 * (dx / dlen)
  }
  tt <- seq(0, 1, length.out = 20)
  bx <- (1 - tt)^2 * x0 + 2 * (1 - tt) * tt * mx + tt^2 * x1
  by <- (1 - tt)^2 * y0 + 2 * (1 - tt) * tt * my + tt^2 * y1
  lw <- 0.25 + 1.35 * (non_self$weight[k] / w_max)
  curve_pts[[k]] <- data.frame(eid = k, x = bx, y = by, col = col_map[non_self$source[k]], lw = lw, stringsAsFactors = FALSE)
}
cdf <- if (length(curve_pts) > 0L) dplyr::bind_rows(curve_pts) else data.frame(eid = integer(0), x = numeric(0), y = numeric(0), col = character(0), lw = numeric(0))

lbl_fs <- max(4.6, min(7.4, 8.0 - max(0, n_nodes - 18) * 0.08))
pad_r <- 1.0 + max(0.32, max(nchar(nodes)) * 0.024)

p <- ggplot2::ggplot() +
  ggplot2::geom_path(
    data = cdf, ggplot2::aes(x = x, y = y, group = eid, colour = col, linewidth = lw),
    alpha = 0.78, lineend = "round",
    arrow = grid::arrow(type = "closed", length = grid::unit(if (n_nodes > 30L) 0.08 else 0.11, "cm"))
  ) +
  ggplot2::scale_colour_identity() +
  ggplot2::scale_linewidth_identity() +
  ggplot2::geom_point(data = ndf, ggplot2::aes(x = x, y = y), fill = ndf$col, colour = "#111111", shape = 21, size = if (n_nodes > 30L) 2.2 else 3.2, stroke = 0.45) +
  ggplot2::geom_text(data = ndf, ggplot2::aes(x = lx, y = ly, label = node, angle = rot, hjust = hjust),
                     size = lbl_fs / 2.845, colour = "#111111") +
  ggplot2::coord_fixed(ratio = 1, xlim = c(-pad_r, pad_r), ylim = c(-pad_r, pad_r), clip = "off") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(6, 6, 6, 6))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(5.6, min(8.2, 4.8 + n_nodes * 0.06))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else w_in
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
