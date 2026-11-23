suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(ggh4x); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "nk_receptor_heatmap.csv"), show_col_types = FALSE)
cat_ord <- unique(as.character(df$category))
cat_lbl_map <- c(
  "Immature" = "Immature", "Mature" = "Mature", "Activating" = "Activating\nreceptor",
  "Coreceptor" = "Coreceptor", "Inhibitory_HLA" = "Inhibitory\n(HLA dep.)", "Inhibitory_nonHLA" = "Inhibitory\n(non-HLA)"
)
cat_lbl <- ifelse(cat_ord %in% names(cat_lbl_map), cat_lbl_map[cat_ord], cat_ord)
cat_cols <- rep(c("#B4D496", "#F4B06A", "#70A8D8", "#4A7EB8", "#94B864", "#C8A6D4"), length.out = length(cat_ord))

df <- df %>%
  dplyr::mutate(
    cat_title = factor(ifelse(category %in% names(cat_lbl_map), cat_lbl_map[category], category), levels = unique(cat_lbl)),
    z_clip = pmax(pmin(z_score, 1.5), -1.5)
  )

strip_th <- ggh4x::strip_themed(
  background_x = ggh4x::elem_list_rect(fill = cat_cols, color = NA),
  text_x = ggh4x::elem_list_text(color = "black", face = "bold", family = "serif", size = 8.0)
)

p <- ggplot2::ggplot(df, ggplot2::aes(x = gene, y = nk_subtype, fill = z_clip)) +
  ggplot2::geom_tile(color = "white", linewidth = 0.85) +
  ggh4x::facet_grid2(~ cat_title, scales = "free_x", space = "free_x", strip = strip_th) +
  ggplot2::scale_fill_gradientn(colours = c("#6B92C9", "#E8EAEE", "#D98C8E"), limits = c(-1.5, 1.5), name = "Scale\nexpression") +
  ggplot2::labs(title = title_txt, x = NULL, y = NULL) +
  theme_jtm_serif(base_size = 9.0) +
  ggplot2::theme(
    panel.spacing = ggplot2::unit(5.0, "pt"),
    axis.line = ggplot2::element_blank(),
    axis.ticks = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(angle = 45, hjust = 1, size = 8.0),
    legend.position = "left",
    legend.key.height = ggplot2::unit(0.36, "cm"),
    legend.key.width = ggplot2::unit(0.32, "cm")
  )


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
