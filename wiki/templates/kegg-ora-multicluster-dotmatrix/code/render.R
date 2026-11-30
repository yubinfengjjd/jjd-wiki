#!/usr/bin/env Rscript
# Template: kegg-ora-multicluster-dotmatrix (Iron Law 7/8 Gold)
# Interface: ora-enrichment-table.csv (cluster, pathway_id, description, count, p_value, p_adjust)

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(stringr)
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

csv_path <- file.path(data_dir, "ora-enrichment-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("cluster", "description", "count", "p_adjust") %in% colnames(df)))

df$cluster <- factor(as.character(df$cluster), levels = unique(as.character(df$cluster)))
df$count <- as.numeric(df$count)
df$neg_log10_padj <- -log10(pmax(as.numeric(df$p_adjust), 1e-300))

wrap_w <- if (!is.null(style$wrap_width)) as.integer(style$wrap_width) else 40L
df$term_lbl <- stringr::str_wrap(as.character(df$description), width = wrap_w)

# Order pathways by dominant cluster then significance
pw_ord <- df %>%
  dplyr::group_by(term_lbl) %>%
  dplyr::summarise(first_cl = min(as.integer(cluster)), peak = max(neg_log10_padj), .groups = "drop") %>%
  dplyr::arrange(dplyr::desc(first_cl), peak)
df$term_lbl <- factor(df$term_lbl, levels = pw_ord$term_lbl)

nc <- length(levels(df$cluster)); np <- nrow(pw_ord)
y_fs <- max(5.6, min(7.6, 8.0 - max(0, np - 16) * 0.08))
x_fs <- max(5.8, min(7.8, 8.0 - max(0, nc - 12) * 0.08))

p <- ggplot2::ggplot(df, ggplot2::aes(x = cluster, y = term_lbl, size = count, colour = neg_log10_padj)) +
  ggplot2::geom_point(alpha = 0.92) +
  ggplot2::scale_colour_gradientn(colours = c("#4575B4", "#91BFDB", "#FEE090", "#FC8D59", "#D73027"),
                                  name = expression(-log[10](italic(p)[adj]))) +
  ggplot2::scale_size_continuous(range = c(1.6, 5.0), name = "Count") +
  ggplot2::labs(x = NULL, y = NULL) +
  ggplot2::theme_bw(base_size = 8.4) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(colour = "#111111", fill = NA, linewidth = 0.60),
    panel.grid.major = ggplot2::element_line(colour = "#ECEEEF", linewidth = 0.35),
    panel.grid.minor = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(angle = 45, hjust = 1, vjust = 1, size = x_fs, colour = "#111111"),
    axis.text.y = ggplot2::element_text(size = y_fs, colour = "#111111", lineheight = 0.88),
    legend.position = "right",
    legend.title = ggplot2::element_text(size = 7.0, face = "bold"),
    legend.text = ggplot2::element_text(size = 6.4),
    plot.margin = ggplot2::margin(6, 8, 6, 6)
  ) +
  ggplot2::guides(colour = ggplot2::guide_colorbar(barwidth = grid::unit(0.26, "cm"), barheight = grid::unit(1.8, "cm"), frame.colour = "#111111", frame.linewidth = 0.35))

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.2, min(11.0, 3.6 + nc * 0.34))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.6, min(10.5, 1.8 + np * 0.30))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
