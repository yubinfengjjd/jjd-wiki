suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "lodo_pr_curves.csv"), show_col_types = FALSE)
ds_lvls <- unique(as.character(df$dataset))
pal <- setNames(rep(c("#3B6EA5", "#D96B6B", "#4E9A51", "#8E6BBF"), length.out = length(ds_lvls)), ds_lvls)

meta_lbl <- df %>%
  dplyr::group_by(dataset) %>%
  dplyr::summarise(auprc = dplyr::first(auprc), prev = dplyr::first(prevalence), .groups = "drop") %>%
  dplyr::mutate(ann = sprintf("AUPRC = %.3f\nPrevalence = %.3f", auprc, prev))

p <- ggplot2::ggplot(df, ggplot2::aes(x = recall, y = precision, color = dataset)) +
  ggplot2::geom_hline(data = meta_lbl, ggplot2::aes(yintercept = prev), linetype = "dashed", color = "#777777", linewidth = 0.55) +
  ggplot2::geom_path(linewidth = 1.05) +
  ggplot2::geom_text(data = meta_lbl, ggplot2::aes(x = 0.96, y = 0.92, label = ann),
                     inherit.aes = FALSE, hjust = 1, vjust = 1, size = 2.9, fontface = "bold.italic", family = "serif", color = "#111111") +
  ggplot2::facet_wrap(~ dataset, nrow = 1) +
  ggplot2::scale_color_manual(values = pal, guide = "none") +
  ggplot2::coord_cartesian(xlim = c(0, 1), ylim = c(0, 1)) +
  ggplot2::labs(title = title_txt, x = "Recall", y = "Precision") +
  theme_jtm_serif(base_size = 9.0) +
  ggplot2::theme(
    panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.60),
    axis.line = ggplot2::element_blank(),
    strip.background = ggplot2::element_rect(fill = "#EEF2F7", color = "black", linewidth = 0.50),
    strip.text = ggplot2::element_text(family = "serif", face = "bold", size = 9.0)
  )


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
