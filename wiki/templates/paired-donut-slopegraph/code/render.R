suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(patchwork); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "paired_tissue_slope.csv"), show_col_types = FALSE)
tissues <- unique(as.character(df$tissue))
lineages <- unique(as.character(df$major_lineage))
df$tissue <- factor(df$tissue, levels = tissues)
df$major_lineage <- factor(df$major_lineage, levels = lineages)
pal <- setNames(rep(c("#F4A7B9", "#E5D86A", "#8FB6DF", "#F2B686", "#96CC96", "#C8A6D4"), length.out = length(lineages)), lineages)

make_donut <- function(t_name) {
  sub <- df %>% dplyr::filter(tissue == t_name)
  ggplot2::ggplot(sub, ggplot2::aes(x = 2, y = prop, fill = major_lineage)) +
    ggplot2::geom_col(width = 0.85, color = "white", linewidth = 0.5) +
    ggplot2::coord_polar(theta = "y") +
    ggplot2::xlim(0.75, 2.55) +
    ggplot2::scale_fill_manual(values = pal, guide = "none") +
    ggplot2::labs(title = t_name) +
    ggplot2::theme_void(base_family = "serif") +
    ggplot2::theme(plot.title = ggplot2::element_text(family = "serif", face = "bold", size = 9.5, hjust = 0.5))
}

donuts <- patchwork::wrap_plots(lapply(tissues, make_donut), nrow = 1)

p_slope <- ggplot2::ggplot(df, ggplot2::aes(x = tissue, y = prop, group = major_lineage, color = major_lineage)) +
  ggplot2::geom_line(linewidth = 0.95, color = "#333333") +
  ggplot2::geom_point(size = 5.2, alpha = 0.95) +
  ggplot2::scale_color_manual(values = pal, name = "Lineage") +
  ggplot2::scale_y_continuous(limits = c(0, max(df$prop, na.rm = TRUE) * 1.12), expand = c(0.02, 0.02)) +
  ggplot2::labs(x = NULL, y = "Proportion") +
  theme_jtm_serif(base_size = 9.5) +
  ggplot2::theme(
    axis.text.x = ggplot2::element_text(angle = 35, hjust = 1, face = "bold", size = 9.5),
    legend.position = "left",
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.65),
    axis.line = ggplot2::element_blank()
  )

p <- (patchwork::plot_spacer() | donuts) / p_slope +
  patchwork::plot_layout(heights = c(0.28, 0.72), widths = c(0.28, 0.72)) +
  patchwork::plot_annotation(
    title = title_txt,
    theme = ggplot2::theme(plot.title = ggplot2::element_text(family = "serif", face = "bold", size = 11.5, hjust = 0.5))
  )


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
