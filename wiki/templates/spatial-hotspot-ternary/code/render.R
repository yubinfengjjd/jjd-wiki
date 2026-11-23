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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 6.0
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 5.2
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

df <- readr::read_csv(file.path(data_dir, "spottedpy_ternary.csv"), show_col_types = FALSE)
# Barycentric -> 2D equilateral triangle (top=A, bottom-left=B, bottom-right=C)
h_tri <- sqrt(3) / 2
df_p <- df %>%
  dplyr::mutate(
    tot = pct_cnbp_hot + pct_cnbp_cold + pct_myeloid_hot,
    a = pct_cnbp_hot / pmax(tot, 1e-8),
    b = pct_cnbp_cold / pmax(tot, 1e-8),
    c = pct_myeloid_hot / pmax(tot, 1e-8),
    tx = 0.5 * a + c,
    ty = h_tri * a
  )
cent <- df_p %>%
  dplyr::group_by(signature) %>%
  dplyr::summarise(tx = mean(tx, na.rm = TRUE), ty = mean(ty, na.rm = TRUE), .groups = "drop")

tri_border <- data.frame(x = c(0, 1, 0.5, 0), y = c(0, 0, h_tri, 0))
grid_lines <- dplyr::bind_rows(lapply(c(0.25, 0.50, 0.75), function(f) {
  dplyr::bind_rows(
    data.frame(g = paste0("a", f), x = c(0.5 * f, 1 - 0.5 * f), y = c(h_tri * f, h_tri * f)),
    data.frame(g = paste0("b", f), x = c(1 - f, 0.5 * (1 - f)), y = c(0, h_tri * (1 - f))),
    data.frame(g = paste0("c", f), x = c(f, 0.5 * f + 0.5 * (1 - f) + 0.5 * f), y = c(0, h_tri * (1 - f)))
  )
}))
grid_lines <- dplyr::bind_rows(lapply(c(0.25, 0.50, 0.75), function(f) {
  dplyr::bind_rows(
    data.frame(g = paste0("a", f), x = c(0.5 * f, 1 - 0.5 * f), y = c(h_tri * f, h_tri * f)),
    data.frame(g = paste0("b", f), x = c(1 - f, 0.5 * (1 - f)), y = c(0, h_tri * (1 - f))),
    data.frame(g = paste0("c", f), x = c(f, 0.5 + 0.5 * f), y = c(0, h_tri * (1 - f)))
  )
}))
sig_cols <- rep(c("#D95F59", "#4C8AC4", "#5EA688", "#E6A23C", "#9B7CC4", "#D97592"), length.out = nrow(cent))
names(sig_cols) <- cent$signature

p <- ggplot2::ggplot() +
  ggplot2::geom_path(data = grid_lines, ggplot2::aes(x = x, y = y, group = g), linetype = "dotted", color = "#CBD5E1", linewidth = 0.45) +
  ggplot2::geom_path(data = tri_border, ggplot2::aes(x = x, y = y), color = "#1E293B", linewidth = 0.85) +
  ggplot2::geom_point(data = df_p, ggplot2::aes(x = tx, y = ty, color = signature), size = 1.4, alpha = 0.40) +
  ggplot2::geom_point(data = cent, ggplot2::aes(x = tx, y = ty, fill = signature), shape = 21, size = 4.4, color = "#111111", stroke = 0.8) +
  ggplot2::annotate("text", x = 0.50, y = h_tri + 0.06, label = "CNBP+ Macrophage\nHotspots", size = 3.0, fontface = "bold") +
  ggplot2::annotate("text", x = -0.02, y = -0.05, label = "CNBP+ Macrophage\nColdspots", hjust = 0.2, size = 2.9, fontface = "bold") +
  ggplot2::annotate("text", x = 1.02, y = -0.05, label = "Other Myeloid\nHotspots", hjust = 0.8, size = 2.9, fontface = "bold") +
  ggplot2::scale_color_manual(values = sig_cols, name = "Signature") +
  ggplot2::scale_fill_manual(values = sig_cols, guide = "none") +
  ggplot2::coord_fixed(xlim = c(-0.18, 1.18), ylim = c(-0.16, h_tri + 0.16), clip = "off") +
  ggplot2::labs(title = if (!is.null(style$title)) style$title else "Spatial Hotspot Ternary Plot") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.title = ggplot2::element_text(size = 10.5, face = "bold", hjust = 0.5),
                 legend.position = "bottom", plot.background = ggplot2::element_rect(fill = "white", color = NA))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
