suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(ggrepel); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "cellchat_signaling_roles.csv"), show_col_types = FALSE) %>%
  dplyr::mutate(
    total_strength = outgoing_strength + incoming_strength,
    lbl_show = ifelse(outgoing_strength > 0 | incoming_strength > 0, cell_type, "")
  )

cts <- unique(as.character(df$cell_type))
pal <- setNames(rep(c("#E26D5C", "#5A9D5A", "#6D94C5", "#E6C74E", "#A879C9", "#F4B183", "#74C476", "#8FAADC", "#C46C6C", "#4B74B2"), length.out = length(cts)), cts)

p <- ggplot2::ggplot(df, ggplot2::aes(x = outgoing_strength, y = incoming_strength, color = cell_type, size = total_strength)) +
  ggplot2::geom_point(alpha = 0.88) +
  ggrepel::geom_text_repel(
    ggplot2::aes(label = lbl_show),
    size = 3.0, fontface = "bold", family = "serif", show.legend = FALSE,
    box.padding = 0.55, point.padding = 0.30, force = 10, max.overlaps = Inf,
    segment.color = "#666666", segment.size = 0.32, min.segment.length = 0, seed = 42
  ) +
  ggplot2::scale_color_manual(values = pal, guide = "none") +
  ggplot2::scale_size_continuous(range = c(2.6, 6.2), name = "Total strength") +
  ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0.12, 0.22))) +
  ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0.22, 0.18))) +
  ggplot2::labs(title = title_txt, x = "Outgoing interaction strength", y = "Incoming interaction strength") +
  theme_jtm_serif(base_size = 9.5) +
  ggplot2::theme(legend.position = "right")


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
