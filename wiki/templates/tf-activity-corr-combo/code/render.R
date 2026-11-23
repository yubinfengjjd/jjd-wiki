suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(tidyr); library(patchwork); library(readr); library(jsonlite)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 7.2
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 5.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title)) as.character(style$title) else ""

theme_jtm_serif <- function(base_size = 9.0) {
  ggplot2::theme_classic(base_size = base_size, base_family = "serif") +
    ggplot2::theme(
      text = ggplot2::element_text(color = "black", family = "serif"),
      axis.line = ggplot2::element_line(color = "black", linewidth = 0.65),
      axis.ticks = ggplot2::element_line(color = "black", linewidth = 0.55),
      axis.text = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.6),
      axis.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size + 0.4),
      plot.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size + 1.2, hjust = 0.5),
      legend.background = ggplot2::element_blank(),
      legend.key = ggplot2::element_blank(),
      legend.text = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.8),
      legend.title = ggplot2::element_text(color = "black", family = "serif", face = "bold", size = base_size - 0.3),
      plot.background = ggplot2::element_rect(fill = "white", color = NA),
      panel.background = ggplot2::element_rect(fill = "white", color = NA)
    )
}

tf_mat <- readr::read_csv(file.path(data_dir, "tf_mean_by_subtype.csv"), show_col_types = FALSE)
tf_cor <- readr::read_csv(file.path(data_dir, "tf_pathway_correlations.csv"), show_col_types = FALSE)
tf_names <- setdiff(colnames(tf_mat), "subtype")
tf_names <- tf_names[seq_len(min(30L, length(tf_names)))]

tf_long <- tf_mat %>%
  dplyr::select(subtype, dplyr::all_of(tf_names)) %>%
  tidyr::pivot_longer(-subtype, names_to = "tf", values_to = "activity") %>%
  dplyr::mutate(tf = factor(tf, levels = tf_names))

subtypes <- unique(as.character(tf_mat$subtype))
st_cols <- setNames(rep(c("#A9D18E", "#5A9D5A", "#77B377", "#67A9CF", "#F4B183", "#E6C74E", "#8FAADC", "#C5B0D5", "#F2A2A2", "#4B74B2"), length.out = length(subtypes)), subtypes)

p_top <- ggplot2::ggplot(tf_long, ggplot2::aes(x = tf, y = activity, group = subtype, color = subtype)) +
  ggplot2::geom_line(linewidth = 0.72, alpha = 0.90) +
  ggplot2::scale_color_manual(values = st_cols, name = NULL) +
  ggplot2::labs(x = NULL, y = "Scale activity") +
  theme_jtm_serif(base_size = 8.5) +
  ggplot2::theme(axis.text.x = ggplot2::element_blank(), axis.ticks.x = ggplot2::element_blank(),
                 panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.65),
                 axis.line = ggplot2::element_blank(),
                 legend.position = "right", legend.key.height = ggplot2::unit(0.32, "cm"))

cor_long <- tf_cor %>%
  dplyr::filter(tf %in% tf_names) %>%
  dplyr::select(tf, `T cell differentiation` = cor_tcell, `Acute inflammatory response` = cor_acute) %>%
  tidyr::pivot_longer(-tf, names_to = "pathway", values_to = "cor") %>%
  dplyr::mutate(tf = factor(tf, levels = tf_names))

p_bot <- ggplot2::ggplot(cor_long, ggplot2::aes(x = tf, y = pathway, fill = cor)) +
  ggplot2::geom_tile(color = "white", linewidth = 0.45) +
  ggplot2::scale_fill_gradient2(low = "#D9E6F2", mid = "#7DA8D6", high = "#1F5A96",
                                midpoint = stats::median(cor_long$cor, na.rm = TRUE), name = "Correlation\ncoefficient") +
  ggplot2::scale_y_discrete(position = "right") +
  ggplot2::labs(x = NULL, y = NULL) +
  theme_jtm_serif(base_size = 8.5) +
  ggplot2::theme(axis.line = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(),
                 axis.text.x = ggplot2::element_text(angle = 90, hjust = 1, vjust = 0.5, size = 7.6),
                 panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.65),
                 legend.position = "right", legend.key.height = ggplot2::unit(0.34, "cm"))

p <- (p_top / p_bot) +
  patchwork::plot_layout(heights = c(0.66, 0.34)) +
  patchwork::plot_annotation(
    title = title_txt,
    theme = ggplot2::theme(plot.title = ggplot2::element_text(family = "serif", face = "bold", size = 11.5, hjust = 0.5))
  )


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
