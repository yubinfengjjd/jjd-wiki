#!/usr/bin/env Rscript
# Template: diffusionmap-loess-bifurcation-trajectory (Iron Law 7/8 Gold)
# Interface: pseudotime-trajectory-table.csv (cell_id, dim1, dim2, pseudotime, branch_state, cluster)
# Supports estimator="loess" (4F/5F) AND estimator="binned_median" (2F), plus layout="dual"|"single"

suppressPackageStartupMessages({
  library(ggplot2)
  library(cowplot)
  library(tidydr)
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

csv_path <- file.path(data_dir, "pseudotime-trajectory-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cell_id", "dim1", "dim2", "pseudotime", "branch_state") %in% colnames(df)))
df$dim1 <- as.numeric(df$dim1); df$dim2 <- as.numeric(df$dim2)
df$pseudotime <- suppressWarnings(as.numeric(df$pseudotime))
df$branch_state <- as.character(df$branch_state)
df$cluster <- if ("cluster" %in% colnames(df) && any(!is.na(df$cluster))) as.character(df$cluster) else df$branch_state
df <- df[is.finite(df$dim1) & is.finite(df$dim2), , drop = FALSE]

estimator <- if (!is.null(style$estimator)) tolower(as.character(style$estimator)) else "loess"
stopifnot(estimator %in% c("loess", "binned_median"))
layout_mode <- if (!is.null(style$layout)) tolower(as.character(style$layout)) else "dual"
loess_span <- if (!is.null(style$loess_span)) as.numeric(style$loess_span) else 0.85

# Compute smooth trajectory curve per branch
branches <- unique(df$branch_state[!is.na(df$branch_state) & nzchar(df$branch_state)])
curve_list <- list()
for (br in branches) {
  sub <- df[df$branch_state == br & is.finite(df$pseudotime), , drop = FALSE]
  if (nrow(sub) < 12L) next
  qlo <- quantile(sub$pseudotime, 0.05, na.rm = TRUE)
  qhi <- quantile(sub$pseudotime, 0.95, na.rm = TRUE)
  if (estimator == "loess" && diff(c(qlo, qhi)) > 1e-6) {
    grid_pt <- seq(qlo, qhi, length.out = 28)
    m1 <- stats::loess(dim1 ~ pseudotime, data = sub, span = loess_span)
    m2 <- stats::loess(dim2 ~ pseudotime, data = sub, span = loess_span)
    px <- as.numeric(stats::predict(m1, newdata = data.frame(pseudotime = grid_pt)))
    py <- as.numeric(stats::predict(m2, newdata = data.frame(pseudotime = grid_pt)))
    ok <- is.finite(px) & is.finite(py)
    if (sum(ok) >= 4L) curve_list[[br]] <- data.frame(branch = br, x = px[ok], y = py[ok], ord = seq_len(sum(ok)))
  } else {
    sub$bin <- cut(sub$pseudotime, breaks = unique(quantile(sub$pseudotime, probs = seq(0, 1, length.out = 8), na.rm = TRUE)), include.lowest = TRUE)
    bm <- sub %>% dplyr::group_by(bin) %>% dplyr::summarise(x = median(dim1), y = median(dim2), pt = median(pseudotime), .groups = "drop") %>% dplyr::arrange(pt)
    if (nrow(bm) >= 3L) curve_list[[br]] <- data.frame(branch = br, x = bm$x, y = bm$y, ord = seq_len(nrow(bm)))
  }
}
curve_df <- if (length(curve_list) > 0L) dplyr::bind_rows(curve_list) else data.frame(branch = character(0), x = numeric(0), y = numeric(0), ord = integer(0))

pal_base <- c("#E64B35","#4DBBD5","#00A087","#3C5488","#F39B7F","#8491B4","#91D1C2","#DC0000","#7E6148","#B09C85","#66A61E","#E7298A","#7570B3","#D95F02")
cl_lvls <- unique(df$cluster)
cl_pal <- setNames(rep_len(pal_base, length(cl_lvls)), cl_lvls)
df$cluster <- factor(df$cluster, levels = cl_lvls)

add_curves <- function(p) {
  if (nrow(curve_df) > 0L) {
    p <- p + ggplot2::geom_path(
      data = curve_df, aes(x = x, y = y, group = branch),
      inherit.aes = FALSE, colour = "#111111", linewidth = 0.85,
      linetype = if (estimator == "binned_median") "dashed" else "solid",
      arrow = grid::arrow(type = "closed", length = grid::unit(0.16, "cm"))
    )
  }
  p
}

p_cl <- ggplot2::ggplot(df, ggplot2::aes(dim1, dim2, colour = cluster)) +
  ggplot2::geom_point(size = 0.75, alpha = 0.85, stroke = 0) +
  ggplot2::scale_colour_manual(values = cl_pal, name = NULL) +
  ggplot2::labs(x = "DC_1", y = "DC_2") +
  tidydr::theme_dr(xlength = 0.18, ylength = 0.18, arrow = grid::arrow(length = grid::unit(0.14, "cm"), type = "closed")) +
  ggplot2::theme(
    panel.grid = ggplot2::element_blank(),
    axis.title = ggplot2::element_text(size = 7.6, colour = "#111111"),
    legend.position = "right",
    legend.text = ggplot2::element_text(size = max(5.6, min(7.2, 7.6 - max(0, length(cl_lvls) - 8) * 0.12))),
    legend.key.size = grid::unit(0.28, "cm"),
    plot.margin = ggplot2::margin(6, 6, 6, 6)
  ) +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 2.4, alpha = 1)))
p_cl <- add_curves(p_cl)

if (layout_mode == "dual") {
  p_pt <- ggplot2::ggplot(df, ggplot2::aes(dim1, dim2, colour = pseudotime)) +
    ggplot2::geom_point(size = 0.75, alpha = 0.88, stroke = 0) +
    ggplot2::scale_colour_gradientn(colours = c("#276419","#B8E186","#F7F7F7","#DE77AE","#8E0152"), na.value = "#D9D9D9", name = "Pseudotime") +
    ggplot2::labs(x = "DC_1", y = "DC_2") +
    tidydr::theme_dr(xlength = 0.18, ylength = 0.18, arrow = grid::arrow(length = grid::unit(0.14, "cm"), type = "closed")) +
    ggplot2::theme(
      panel.grid = ggplot2::element_blank(),
      axis.title = ggplot2::element_text(size = 7.6, colour = "#111111"),
      legend.position = "right",
      legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
      legend.text = ggplot2::element_text(size = 6.2),
      plot.margin = ggplot2::margin(6, 6, 6, 6)
    ) +
    ggplot2::guides(colour = ggplot2::guide_colorbar(barwidth = grid::unit(0.26, "cm"), barheight = grid::unit(1.8, "cm"), frame.colour = "#111111", frame.linewidth = 0.35))
  p_pt <- add_curves(p_pt)
  p_out <- cowplot::plot_grid(p_cl, p_pt, ncol = 2, rel_widths = c(1.12, 1.0))
  w_def <- 8.4; h_def <- 3.6
} else {
  p_out <- p_cl
  w_def <- 4.8; h_def <- 3.8
}

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else w_def
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else h_def
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_out, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_out, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_out, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
