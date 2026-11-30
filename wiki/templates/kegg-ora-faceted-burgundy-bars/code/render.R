#!/usr/bin/env Rscript
# Template: kegg-ora-faceted-burgundy-bars (Iron Law 7/8 Gold)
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
stopifnot(all(c("cluster", "pathway_id", "description", "count", "p_adjust") %in% colnames(df)))
df$cluster <- factor(as.character(df$cluster), levels = unique(as.character(df$cluster)))
df$neg_log10_padj <- -log10(pmax(as.numeric(df$p_adjust), 1e-300))
df$count <- as.integer(df$count)

top_n <- if (!is.null(style$top_n)) as.integer(style$top_n) else 5L
max_ch <- if (!is.null(style$max_term_chars)) as.integer(style$max_term_chars) else 34L
df <- df %>%
  dplyr::group_by(cluster) %>%
  dplyr::arrange(dplyr::desc(neg_log10_padj)) %>%
  dplyr::slice_head(n = top_n) %>%
  dplyr::ungroup() %>%
  dplyr::mutate(
    term_short = ifelse(nchar(description) > max_ch, paste0(substr(description, 1, max_ch - 3), "..."), as.character(description)),
    term_key = paste0(as.character(cluster), "___", term_short)
  ) %>%
  dplyr::arrange(cluster, neg_log10_padj)
df$term_key <- factor(df$term_key, levels = unique(df$term_key))
lab_map <- setNames(df$term_short, as.character(df$term_key))

nc_cl <- length(levels(df$cluster))
ncol_v <- if (!is.null(style$ncol)) as.integer(style$ncol) else min(3L, max(2L, ceiling(sqrt(nc_cl))))
nrow_v <- ceiling(nc_cl / ncol_v)
bar_col <- if (!is.null(style$bar_color)) as.character(style$bar_color) else "#8B2635"

p <- ggplot2::ggplot(df, ggplot2::aes(x = neg_log10_padj, y = term_key)) +
  ggplot2::geom_col(fill = bar_col, width = 0.68) +
  ggplot2::geom_text(ggplot2::aes(label = count), hjust = -0.25, size = 2.2, colour = "#111111", fontface = "bold") +
  ggplot2::scale_y_discrete(labels = lab_map) +
  ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0, 0.24))) +
  ggplot2::facet_wrap(~ cluster, ncol = ncol_v, scales = "free") +
  ggplot2::labs(x = expression(-log[10](italic(p)[adj])), y = NULL) +
  ggplot2::theme_classic(base_size = 8.0) +
  ggplot2::theme(
    strip.background = ggplot2::element_blank(),
    strip.text = ggplot2::element_text(size = 8.0, face = "bold", colour = "#111111"),
    axis.text.y = ggplot2::element_text(size = 6.4, colour = "#111111"),
    axis.text.x = ggplot2::element_text(size = 6.6, colour = "#111111"),
    axis.title.x = ggplot2::element_text(size = 7.6, colour = "#111111"),
    panel.spacing = grid::unit(0.35, "cm"),
    plot.margin = ggplot2::margin(6, 10, 6, 6)
  )

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(6.4, ncol_v * 3.1)
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.6, nrow_v * 2.15)
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
