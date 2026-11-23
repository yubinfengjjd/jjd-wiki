suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(ggdist); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "spottedpy_hotspot_distances.csv"), show_col_types = FALSE) %>%
  dplyr::mutate(
    ref_state = ifelse(grepl("_hot$", primary_variable), "CNBP+ Hotspot", "CNBP+ Coldspot"),
    ref_state = factor(ref_state, levels = c("CNBP+ Hotspot", "CNBP+ Coldspot")),
    target_lbl = gsub("_hot$", "", comparison_variable),
    target_lbl = gsub("_", " ", target_lbl)
  )

pvals <- df %>%
  dplyr::group_by(target_lbl) %>%
  dplyr::summarise(
    pv = tryCatch(stats::wilcox.test(min_distance ~ ref_state)$p.value, error = function(e) NA_real_),
    xmax = max(min_distance, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  dplyr::mutate(plbl = ifelse(pv < 2.2e-16, "P < 2.2e-16", ifelse(pv < 0.001, sprintf("P = %.2e", pv), sprintf("P = %.3f", pv))))

p <- ggplot2::ggplot(df, ggplot2::aes(x = min_distance, y = target_lbl, fill = ref_state, color = ref_state)) +
  ggdist::stat_halfeye(
    data = dplyr::filter(df, ref_state == "CNBP+ Hotspot"),
    side = "top", .width = c(0.5, 0.9), slab_alpha = 0.78, point_size = 2.0,
    slab_color = "#111111", slab_linewidth = 0.45, scale = 0.42
  ) +
  ggdist::stat_halfeye(
    data = dplyr::filter(df, ref_state == "CNBP+ Coldspot"),
    side = "bottom", .width = c(0.5, 0.9), slab_alpha = 0.78, point_size = 2.0,
    slab_color = "#111111", slab_linewidth = 0.45, scale = 0.42
  ) +
  ggplot2::geom_text(
    data = pvals, ggplot2::aes(x = max(xmax) * 1.04, y = target_lbl, label = plbl),
    inherit.aes = FALSE, hjust = 0, size = 3.1, fontface = "bold.italic", family = "serif", color = "black"
  ) +
  ggplot2::scale_fill_manual(values = c("CNBP+ Hotspot" = "#E26D5C", "CNBP+ Coldspot" = "#7FA6CE"), name = NULL) +
  ggplot2::scale_color_manual(values = c("CNBP+ Hotspot" = "#9E2A2B", "CNBP+ Coldspot" = "#2B5B84"), name = NULL) +
  ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0.03, 0.24))) +
  ggplot2::labs(title = title_txt, x = "Minimum spatial distance (Spot units)", y = NULL) +
  theme_jtm_serif(base_size = 9.2) +
  ggplot2::theme(legend.position = "top")


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
