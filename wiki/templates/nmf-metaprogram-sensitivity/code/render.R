suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(cowplot)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 12.0
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 7.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title)) as.character(style$title) else ""

sens_df <- readr::read_csv(file.path(data_dir, "nmp_sensitivity.csv"), show_col_types = FALSE)
stopifnot(
  nrow(sens_df) >= 9,
  all(is.finite(sens_df$sample_coverage)),
  all(is.finite(sens_df$silhouette)),
  all(is.finite(sens_df$within_similarity)),
  all(is.finite(sens_df$n_consensus_genes)),
  all(is.finite(sens_df$n_constituent_programs)),
  stats::sd(sens_df$silhouette) > 0
)

nmp_lvls <- as.character(sort(unique(sens_df$nMP)))
sens_df$nMP_f <- factor(as.character(sens_df$nMP), levels = nmp_lvls)

theme_npj_base <- function(base_size = 7.5) {
  ggplot2::theme_classic(base_size = base_size, base_family = "sans") +
    ggplot2::theme(
      plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line        = ggplot2::element_line(colour = "#222222", linewidth = 0.4),
      axis.ticks       = ggplot2::element_line(colour = "#222222", linewidth = 0.35),
      axis.text        = ggplot2::element_text(colour = "#1A1A1A"),
      axis.title       = ggplot2::element_text(colour = "#111111")
    )
}

tag_panel <- function(p, lbl) {
  cowplot::ggdraw(p) +
    cowplot::draw_label(lbl, x = 0.015, y = 0.985, hjust = 0, vjust = 1,
                        fontfamily = "sans", fontface = "bold", size = 11.5, colour = "#000000")
}

make_sens_panel <- function(col_y, ttl, ylab_txt, stroke_col, fill_col, ylims = NULL) {
  med_df <- sens_df %>%
    dplyr::group_by(nMP_f) %>%
    dplyr::summarise(med = stats::median(.data[[col_y]], na.rm = TRUE), .groups = "drop")

  p <- ggplot2::ggplot(sens_df, ggplot2::aes(x = nMP_f, y = .data[[col_y]])) +
    ggplot2::geom_boxplot(width = 0.56, fill = fill_col, colour = stroke_col,
                          linewidth = 0.55, outlier.shape = NA) +
    ggplot2::geom_jitter(width = 0.14, height = 0, shape = 21, fill = "white",
                         colour = stroke_col, size = 1.65, stroke = 0.55, alpha = 0.90) +
    ggplot2::geom_line(data = med_df, ggplot2::aes(x = nMP_f, y = med, group = 1),
                       inherit.aes = FALSE, colour = "#222222", linewidth = 0.45, linetype = "dashed") +
    ggplot2::geom_point(data = med_df, ggplot2::aes(x = nMP_f, y = med),
                        inherit.aes = FALSE, shape = 18, size = 2.6, colour = "#111111") +
    ggplot2::labs(title = ttl, x = "Number of consensus metaprograms (nMP)", y = ylab_txt) +
    theme_npj_base(base_size = 7.5) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(size = 8.4, face = "bold", hjust = 0.5, margin = ggplot2::margin(b = 4)),
      axis.title = ggplot2::element_text(size = 7.2),
      axis.text = ggplot2::element_text(size = 6.8),
      plot.margin = ggplot2::margin(10, 8, 6, 10)
    )
  if (!is.null(ylims)) p <- p + ggplot2::coord_cartesian(ylim = ylims)
  p
}

set.seed(42)
p_A <- make_sens_panel("sample_coverage",        "Sample coverage",
                       "Sample coverage",        "#68737E", "#D6DBE0", c(0, 1.04))
p_B <- make_sens_panel("silhouette",             "Average silhouette width",
                       "Silhouette width",       "#DF9046", "#F3D3B3", c(0, 1.04))
p_C <- make_sens_panel("within_similarity",      "Within-metaprogram similarity",
                       "Mean cosine similarity", "#2DB1DC", "#C3E9F4", c(0, 1.04))
p_D <- make_sens_panel("n_consensus_genes",      "Number of consensus genes",
                       "Number of genes",        "#C26F6D", "#EACECE", c(0, max(sens_df$n_consensus_genes) * 1.08))
p_E <- make_sens_panel("n_constituent_programs", "Number of constituent NMF programs",
                       "Number of programs",     "#69A68B", "#C4DFD2", c(0, max(sens_df$n_constituent_programs) * 1.08))

row1 <- cowplot::plot_grid(tag_panel(p_A, "A"), tag_panel(p_B, "B"), tag_panel(p_C, "C"), nrow = 1)
row2 <- cowplot::plot_grid(tag_panel(p_D, "D"), tag_panel(p_E, "E"), NULL, nrow = 1)
body <- cowplot::plot_grid(row1, row2, ncol = 1, rel_heights = c(1, 1))

if (nzchar(title_txt)) {
  hdr <- ggplot2::ggplot() +
    ggplot2::annotate("text", x = 0.5, y = 0.5, label = title_txt, size = 3.4, fontface = "bold", colour = "#111111") +
    ggplot2::theme_void()
  p_final <- cowplot::plot_grid(hdr, body, ncol = 1, rel_heights = c(0.055, 0.945))
} else {
  p_final <- body
}

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
