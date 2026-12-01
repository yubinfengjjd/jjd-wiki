#!/usr/bin/env Rscript
# Template: dual-strip-lr-arrow-dotplot (Iron Law 7/8 Gold)
# Driven strictly by real expression table `render-dotplot-long.csv` + standalone pairing list `lr_pairs.csv` (NEVER fakes CellChat prob!)

suppressPackageStartupMessages({
  library(ggplot2)
  library(cowplot)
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

dot_csv <- file.path(data_dir, "render-dotplot-long.csv")
pair_csv <- file.path(data_dir, "lr_pairs.csv")
stopifnot(file.exists(dot_csv), file.exists(pair_csv))

dots <- as.data.frame(readr::read_csv(dot_csv, show_col_types = FALSE))
pairs <- as.data.frame(readr::read_csv(pair_csv, show_col_types = FALSE))
stopifnot(all(c("group", "feature", "avg_expression", "pct_expressed") %in% colnames(dots)))
stopifnot(all(c("ligand", "receptor") %in% colnames(pairs)))
dots$avg_expr <- as.numeric(dots$avg_expression)
dots$pct_expr <- as.numeric(dots$pct_expressed)

grps <- unique(as.character(dots$group))
stopifnot(length(grps) >= 2L)
# Strip roles are bound by explicit parameters (style$ligand_group / style$receptor_group) or, if absent,
# identified from the pairing list itself (the group that holds the listed ligands / receptors) -- NEVER by row order.
cov_lig <- vapply(grps, function(g) sum(unique(as.character(pairs$ligand)) %in% as.character(dots$feature[dots$group == g])), numeric(1))
cov_rec <- vapply(grps, function(g) sum(unique(as.character(pairs$receptor)) %in% as.character(dots$feature[dots$group == g])), numeric(1))
lig_grp <- if (!is.null(style$ligand_group) && nzchar(as.character(style$ligand_group))) as.character(style$ligand_group) else grps[which.max(cov_lig)]
rec_grp <- if (!is.null(style$receptor_group) && nzchar(as.character(style$receptor_group))) as.character(style$receptor_group) else grps[which.max(cov_rec)]
if (!(lig_grp %in% grps) || !(rec_grp %in% grps) || identical(lig_grp, rec_grp)) {
  stop(sprintf("dual-strip-lr-arrow-dotplot: cannot bind ligand/receptor strips (ligand_group='%s', receptor_group='%s'; available groups: %s). Set style.ligand_group and style.receptor_group.",
               lig_grp, rec_grp, paste(grps, collapse = ", ")))
}

d_lig <- dots[dots$group == lig_grp, , drop = FALSE]
d_rec <- dots[dots$group == rec_grp, , drop = FALSE]
lig_ord <- unique(as.character(d_lig$feature))
rec_ord <- unique(as.character(d_rec$feature))
d_lig$x <- match(as.character(d_lig$feature), lig_ord)
d_rec$x <- match(as.character(d_rec$feature), rec_ord)

expr_max <- max(as.numeric(dots$avg_expr), 0.1, na.rm = TRUE)
pct_max  <- max(as.numeric(dots$pct_expr), 10, na.rm = TRUE)
nx_max   <- max(length(lig_ord), length(rec_ord))
# Map both strips onto shared [0.5, nx_max + 0.5] x-axis for crisp exact diagonal arrows!
d_lig$x_pos <- if (length(lig_ord) > 1L) scales::rescale(d_lig$x, to = c(1, nx_max)) else (nx_max + 1) / 2
d_rec$x_pos <- if (length(rec_ord) > 1L) scales::rescale(d_rec$x, to = c(1, nx_max)) else (nx_max + 1) / 2
d_lig$y_pos <- 3.0
d_rec$y_pos <- 1.0
d_all <- dplyr::bind_rows(d_lig, d_rec)

lig_xmap <- setNames(d_lig$x_pos, as.character(d_lig$feature))
rec_xmap <- setNames(d_rec$x_pos, as.character(d_rec$feature))
pairs$x0 <- unname(lig_xmap[as.character(pairs$ligand)])
pairs$x1 <- unname(rec_xmap[as.character(pairs$receptor)])
unmatched <- !(is.finite(pairs$x0) & is.finite(pairs$x1))
if (any(unmatched)) {
  message("dual-strip-lr-arrow-dotplot: ", sum(unmatched), " pair(s) skipped, endpoint(s) not found in strips: ",
          paste(sprintf("%s->%s [%s%s]", pairs$ligand[unmatched], pairs$receptor[unmatched],
                        ifelse(is.finite(pairs$x0[unmatched]), "", "ligand missing in strip '" ),
                        ifelse(is.finite(pairs$x0[unmatched]), ifelse(is.finite(pairs$x1[unmatched]), "", "receptor missing in strip '"), "")), collapse = "; "),
          " (ligand strip='", lig_grp, "', receptor strip='", rec_grp, "')")
}
pairs <- pairs[!unmatched, , drop = FALSE]
if (nrow(pairs) == 0L) {
  stop(sprintf("dual-strip-lr-arrow-dotplot: 0 of the supplied pairs match strips (ligand strip='%s', receptor strip='%s'). Check ligand/receptor names or style.ligand_group / style.receptor_group.", lig_grp, rec_grp))
}

lbl_fs <- max(5.8, min(7.6, 7.8 - max(0, nx_max - 10) * 0.12))

p <- ggplot2::ggplot() +
  ggplot2::annotate("rect", xmin = 0.45, xmax = nx_max + 0.55, ymin = 2.68, ymax = 3.32, fill = "white", colour = "#111111", linewidth = 0.65) +
  ggplot2::annotate("rect", xmin = 0.45, xmax = nx_max + 0.55, ymin = 0.68, ymax = 1.32, fill = "white", colour = "#111111", linewidth = 0.65) +
  ggplot2::geom_segment(data = d_lig, ggplot2::aes(x = x_pos, xend = x_pos, y = 2.68, yend = 3.32), colour = "#EAEAEA", linewidth = 0.35) +
  ggplot2::geom_segment(data = d_rec, ggplot2::aes(x = x_pos, xend = x_pos, y = 0.68, yend = 1.32), colour = "#EAEAEA", linewidth = 0.35) +
  ggplot2::geom_point(data = d_all, ggplot2::aes(x = x_pos, y = y_pos, colour = avg_expr, size = pct_expr)) +
  ggplot2::geom_text(data = d_lig, ggplot2::aes(x = x_pos, y = 2.58, label = feature), angle = 90, hjust = 1, vjust = 0.5, size = lbl_fs / 2.845, colour = "#111111") +
  ggplot2::geom_text(data = d_rec, ggplot2::aes(x = x_pos, y = 1.42, label = feature), angle = 90, hjust = 0, vjust = 0.5, size = lbl_fs / 2.845, colour = "#111111") +
  ggplot2::geom_segment(data = pairs, ggplot2::aes(x = x0, xend = x1, y = 2.15, yend = 1.85), colour = "#111111", linewidth = 0.55,
                        arrow = grid::arrow(type = "closed", length = grid::unit(0.11, "cm"))) +
  ggplot2::annotate("text", x = 0.30, y = 3.0, label = lig_grp, hjust = 1, size = 3.0, fontface = "bold", colour = "#111111") +
  ggplot2::annotate("text", x = 0.30, y = 1.0, label = rec_grp, hjust = 1, size = 3.0, fontface = "bold", colour = "#111111") +
  ggplot2::scale_colour_gradientn(colours = c("#D9D9D9", "#F4A582", "#D73027", "#A50F15"), limits = c(0, expr_max), name = "Average\nExpression") +
  ggplot2::scale_size_continuous(range = c(1.2, 5.2), limits = c(0, pct_max), name = "Percent\nExpressed") +
  ggplot2::coord_cartesian(xlim = c(-0.9, nx_max + 0.7), ylim = c(0.55, 3.45), clip = "off") +
  ggplot2::theme_void() +
  ggplot2::theme(
    legend.position = "right",
    legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
    legend.text = ggplot2::element_text(size = 6.4),
    plot.margin = ggplot2::margin(6, 8, 6, 12)
  ) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(barwidth = grid::unit(0.24, "cm"), barheight = grid::unit(1.4, "cm"), frame.colour = "#111111", frame.linewidth = 0.35))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.2, min(11.0, 2.6 + nx_max * 0.42))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 3.6
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
