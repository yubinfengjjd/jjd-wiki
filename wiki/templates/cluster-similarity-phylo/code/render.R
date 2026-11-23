suppressPackageStartupMessages({
  library(ape); library(ggplot2); library(ggrepel); library(readr); library(jsonlite)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 6.0
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 5.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

dm <- utils::read.csv(file.path(data_dir, "similarity_dist_matrix.csv"), row.names = 1, check.names = FALSE)
hc <- stats::hclust(stats::as.dist(as.matrix(dm)), method = "average")
phylo_obj <- ape::as.phylo(hc)
tmp_pdf <- tempfile(fileext = ".pdf")
grDevices::pdf(tmp_pdf)
ape::plot.phylo(phylo_obj, type = "unrooted", show.tip.label = FALSE)
lp <- get("last_plot.phylo", envir = ape::.PlotPhyloEnv)
grDevices::dev.off()
unlink(tmp_pdf)

n_tips <- length(phylo_obj$tip.label)
nodes <- data.frame(
  node = seq_along(lp$xx), x = lp$xx, y = lp$yy,
  is_tip = seq_along(lp$xx) <= n_tips,
  label = c(phylo_obj$tip.label, rep(NA_character_, length(lp$xx) - n_tips)),
  stringsAsFactors = FALSE
)
nodes$clade <- ifelse(
  grepl("macrophage", nodes$label, ignore.case = TRUE), "Macrophage",
  ifelse(grepl("dendritic|DC", nodes$label, ignore.case = TRUE), "Dendritic cell",
         ifelse(!is.na(nodes$label), "Monocyte", "Internal"))
)
edges <- data.frame(
  x = lp$xx[phylo_obj$edge[, 1]], y = lp$yy[phylo_obj$edge[, 1]],
  xend = lp$xx[phylo_obj$edge[, 2]], yend = lp$yy[phylo_obj$edge[, 2]]
)
tips <- nodes[nodes$is_tip, , drop = FALSE]
xr <- range(nodes$x); yr <- range(nodes$y)
clade_cols <- c("Macrophage" = "#D98A36", "Monocyte" = "#4C8AC4", "Dendritic cell" = "#D97592")

p <- ggplot2::ggplot() +
  ggplot2::geom_segment(data = edges, ggplot2::aes(x = x, y = y, xend = xend, yend = yend), color = "#222222", linewidth = 0.75) +
  ggplot2::geom_point(data = tips, ggplot2::aes(x = x, y = y, color = clade), size = 4.0) +
  ggrepel::geom_text_repel(
    data = tips, ggplot2::aes(x = x, y = y, label = label, color = clade),
    size = 3.0, fontface = "bold", show.legend = FALSE,
    box.padding = 0.45, point.padding = 0.25, force = 3.5, max.overlaps = Inf,
    segment.color = "#888888", segment.size = 0.28, seed = 42
  ) +
  ggplot2::scale_color_manual(values = clade_cols, name = "Lineage") +
  ggplot2::coord_cartesian(xlim = c(xr[1] - 0.65 * diff(xr), xr[2] + 0.65 * diff(xr)),
                           ylim = c(yr[1] - 0.50 * diff(yr), yr[2] + 0.45 * diff(yr)), clip = "off") +
  ggplot2::labs(title = if (!is.null(style$title)) style$title else "Unrooted Cluster Similarity Tree") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.title = ggplot2::element_text(size = 10.5, face = "bold", hjust = 0.5),
                 legend.position = "bottom", plot.background = ggplot2::element_rect(fill = "white", color = NA))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
