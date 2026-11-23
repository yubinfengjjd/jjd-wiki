suppressPackageStartupMessages({
  library(ggplot2); library(ggradar); library(dplyr); library(tidyr); library(readr); library(jsonlite)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 6.0
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 5.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

df <- readr::read_csv(file.path(data_dir, "cell_prop_radar.csv"), show_col_types = FALSE)
wide <- df %>%
  dplyr::select(condition, major_lineage, prop) %>%
  tidyr::pivot_wider(names_from = major_lineage, values_from = prop, values_fill = 0)
gmax <- max(0.2, ceiling(max(as.matrix(wide[, -1, drop = FALSE]), na.rm = TRUE) * 10) / 10)
pal <- c("#A6C8E8", "#F0B7B7", "#F5D0A9", "#D97724", "#4E9A51", "#A879C9", "#7D95C4", "#A9D18E")
n_grp <- nrow(wide)
p <- ggradar::ggradar(
  wide,
  values.radar = c("0%", sprintf("%d%%", round(gmax * 50)), sprintf("%d%%", round(gmax * 100))),
  grid.min = 0, grid.mid = gmax / 2, grid.max = gmax,
  group.colours = rep(pal, length.out = n_grp),
  group.line.width = 1.0, group.point.size = 2.4,
  axis.label.size = 3.2, grid.label.size = 2.8,
  legend.text.size = 8.5, legend.position = "right",
  background.circle.colour = "white", gridline.mid.colour = "#D0D7DE"
) +
  ggplot2::labs(title = if (!is.null(style$title)) style$title else "Cell Proportion Radar") +
  ggplot2::theme(plot.title = ggplot2::element_text(size = 11, face = "bold", hjust = 0.5),
                 plot.background = ggplot2::element_rect(fill = "white", color = NA))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
