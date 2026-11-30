#!/usr/bin/env Rscript
# Template: batch-umap-ratio-patient-prop-panel (Iron Law 7/8 Gold)
# Interfaces: render-umap-groups.csv (batch-colored UMAP) + cell-proportion-stats.csv (tissue ratio + patient-level proportion boxplot & BH stars)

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

umap_csv <- file.path(data_dir, "render-umap-groups.csv")
prop_csv <- file.path(data_dir, "cell-proportion-stats.csv")
stopifnot(file.exists(umap_csv), file.exists(prop_csv))

udf <- as.data.frame(readr::read_csv(umap_csv, show_col_types = FALSE))
pdf_d <- as.data.frame(readr::read_csv(prop_csv, show_col_types = FALSE))
stopifnot(all(c("umap_1", "umap_2", "group") %in% colnames(udf)))
stopifnot(all(c("sample_id", "group", "cell_type", "proportion") %in% colnames(pdf_d)))

udf$group <- factor(as.character(udf$group), levels = unique(as.character(udf$group)))
pal_b <- c("#E64B35","#4DBBD5","#00A087","#3C5488","#F39B7F","#8491B4","#91D1C2","#DC0000","#7E6148","#B09C85","#66A61E","#E7298A")
b_pal <- setNames(rep_len(pal_b, length(levels(udf$group))), levels(udf$group))

p_umap <- ggplot2::ggplot(udf, ggplot2::aes(umap_1, umap_2, colour = group)) +
  ggplot2::geom_point(size = 0.55, alpha = 0.80, stroke = 0) +
  ggplot2::scale_colour_manual(values = b_pal, name = "Batch") +
  ggplot2::labs(x = "UMAP_1", y = "UMAP_2") +
  tidydr::theme_dr(xlength = 0.18, ylength = 0.18, arrow = grid::arrow(length = grid::unit(0.12, "cm"), type = "closed")) +
  ggplot2::theme(panel.grid = ggplot2::element_blank(), axis.title = ggplot2::element_text(size = 7.2),
                 legend.position = "bottom", legend.title = ggplot2::element_text(size = 6.8, face = "bold"),
                 legend.text = ggplot2::element_text(size = 5.8), legend.key.size = grid::unit(0.24, "cm"),
                 plot.margin = ggplot2::margin(6, 4, 4, 4)) +
  ggplot2::guides(colour = ggplot2::guide_legend(ncol = 3, override.aes = list(size = 2.0, alpha = 1)))

cl_ord <- unique(as.character(pdf_d$cell_type))
grp_ord <- unique(as.character(pdf_d$group))
pdf_d$cell_type <- factor(as.character(pdf_d$cell_type), levels = rev(cl_ord))
pdf_d$group <- factor(as.character(pdf_d$group), levels = grp_ord)
pdf_d$proportion <- as.numeric(pdf_d$proportion)

t_pal <- setNames(c("#4DBBD5", "#E64B35", "#00A087", "#3C5488")[seq_len(length(grp_ord))], grp_ord)

ratio_df <- pdf_d %>%
  dplyr::group_by(cell_type, group) %>%
  dplyr::summarise(m = sum(if ("count" %in% colnames(pdf_d)) as.numeric(count) else proportion, na.rm = TRUE), .groups = "drop") %>%
  dplyr::group_by(cell_type) %>%
  dplyr::mutate(frac = m / max(sum(m), 1e-8)) %>% dplyr::ungroup()

max_cl <- max(nchar(cl_ord))
y_fs <- max(5.8, min(7.6, 8.0 - max(0, length(cl_ord) - 10) * 0.08 - max(0, max_cl - 18) * 0.06))

p_ratio <- ggplot2::ggplot(ratio_df, ggplot2::aes(x = frac, y = cell_type, fill = group)) +
  ggplot2::geom_col(width = 0.72, colour = "#222222", linewidth = 0.25) +
  ggplot2::scale_fill_manual(values = t_pal, name = "Tissue") +
  ggplot2::scale_x_continuous(labels = function(x) paste0(round(x * 100), "%"), breaks = c(0, 0.5, 1), expand = c(0, 0)) +
  ggplot2::labs(x = "Ratio", y = NULL) +
  ggplot2::theme_classic(base_size = 8.0) +
  ggplot2::theme(axis.text.y = ggplot2::element_text(size = y_fs, colour = "#111111"),
                 axis.text.x = ggplot2::element_text(size = 6.8, colour = "#111111"),
                 axis.title.x = ggplot2::element_text(size = 7.4),
                 legend.position = "top", legend.title = ggplot2::element_blank(),
                 legend.text = ggplot2::element_text(size = 6.4), legend.key.size = grid::unit(0.28, "cm"),
                 plot.margin = ggplot2::margin(6, 14, 6, 4))

# BH stars per cell_type (consume precomputed p_adj if present; else Kruskal-Wallis BH)
if ("p_adj" %in% colnames(pdf_d) && all(is.finite(suppressWarnings(as.numeric(pdf_d$p_adj))))) {
  st_df <- pdf_d %>% dplyr::group_by(cell_type) %>% dplyr::summarise(q = dplyr::first(as.numeric(p_adj)), .groups = "drop")
} else {
  qs <- vapply(levels(pdf_d$cell_type), function(cl) {
    sub <- pdf_d[pdf_d$cell_type == cl, , drop = FALSE]
    if (length(unique(sub$group)) >= 2L) stats::kruskal.test(proportion ~ group, data = sub)$p.value else 1.0
  }, numeric(1))
  st_df <- data.frame(cell_type = factor(levels(pdf_d$cell_type), levels = levels(pdf_d$cell_type)), q = stats::p.adjust(qs, method = "BH"))
}
st_df$star <- ifelse(st_df$q < 0.001, "***", ifelse(st_df$q < 0.01, "**", ifelse(st_df$q < 0.05, "*", "ns")))
xmax_p <- max(pdf_d$proportion, 0.1, na.rm = TRUE)
st_df$x_pos <- xmax_p * 1.12

p_box <- ggplot2::ggplot(pdf_d, ggplot2::aes(x = proportion, y = cell_type, fill = group)) +
  ggplot2::geom_boxplot(width = 0.62, outlier.shape = NA, position = ggplot2::position_dodge(width = 0.72), linewidth = 0.35, colour = "#222222") +
  ggplot2::geom_point(ggplot2::aes(colour = group), position = ggplot2::position_jitterdodge(jitter.width = 0.12, dodge.width = 0.72), size = 0.65, alpha = 0.75) +
  ggplot2::geom_text(data = st_df, ggplot2::aes(x = x_pos, y = cell_type, label = star), inherit.aes = FALSE, hjust = 0, size = 2.5, fontface = "bold", colour = "#111111") +
  ggplot2::scale_fill_manual(values = t_pal) +
  ggplot2::scale_colour_manual(values = t_pal) +
  ggplot2::scale_x_continuous(limits = c(0, xmax_p * 1.32), expand = c(0.01, 0)) +
  ggplot2::labs(x = "Patient proportion", y = NULL) +
  ggplot2::theme_classic(base_size = 8.0) +
  ggplot2::theme(axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
                 axis.text.x = ggplot2::element_text(size = 6.8, colour = "#111111"),
                 axis.title.x = ggplot2::element_text(size = 7.4),
                 legend.position = "none",
                 plot.margin = ggplot2::margin(22, 10, 6, 14))

# Generous 28 pt gutter between p_ratio ("100%") and p_box ("0.00") ensures > 20 pt dual-axis clearance!
p_out <- cowplot::plot_grid(p_umap, p_ratio, p_box, ncol = 3, rel_widths = c(0.36, 0.31, 0.33), align = "h", axis = "b")

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(8.8, min(12.2, 7.6 + max_cl * 0.06))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.2, min(7.8, 1.8 + length(cl_ord) * 0.34))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_out, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_out, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_out, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
