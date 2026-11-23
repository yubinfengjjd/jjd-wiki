suppressPackageStartupMessages({
  library(ggplot2); library(ggrepel); library(dplyr); library(readr); library(jsonlite); library(scales)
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

df <- readr::read_csv(file.path(data_dir, "multicluster_deg.csv"), show_col_types = FALSE)
top_n <- if (!is.null(style$top_n)) as.integer(style$top_n) else 5L
cl_lvls <- unique(df$cluster)
set.seed(42)
df_p <- df %>%
  dplyr::filter(is.finite(avg_log2FC), avg_log2FC > 0) %>%
  dplyr::mutate(cluster = factor(cluster, levels = cl_lvls)) %>%
  dplyr::group_by(cluster) %>%
  dplyr::arrange(dplyr::desc(avg_log2FC), .by_group = TRUE) %>%
  dplyr::mutate(rank_cl = dplyr::row_number(), is_top = ifelse(rank_cl <= top_n, "Top", "Other"),
                x_jit = as.numeric(cluster) + stats::runif(dplyr::n(), -0.35, 0.35)) %>%
  dplyr::ungroup()
fc_cap <- as.numeric(stats::quantile(df_p$avg_log2FC, 0.992, na.rm = TRUE))
df_p$fc_disp <- pmin(df_p$avg_log2FC, fc_cap)
ymax <- max(df_p$fc_disp, na.rm = TRUE)
tile_df <- data.frame(cluster = factor(cl_lvls, levels = cl_lvls), x = seq_along(cl_lvls))
tile_pal <- rep(c("#A3D6A4", "#A9C4E8", "#F0BA96", "#E4DF82", "#F2B6D2", "#C7C7C7"), length.out = length(cl_lvls))
names(tile_pal) <- cl_lvls

p <- ggplot2::ggplot(df_p, ggplot2::aes(x = x_jit, y = fc_disp)) +
  ggplot2::geom_point(data = dplyr::filter(df_p, is_top == "Other"), ggplot2::aes(color = "No top"), size = 0.95, alpha = 0.45) +
  ggplot2::geom_point(data = dplyr::filter(df_p, is_top == "Top"), ggplot2::aes(color = "Top"), size = 2.0, alpha = 0.96) +
  ggrepel::geom_text_repel(
    data = dplyr::filter(df_p, is_top == "Top"), ggplot2::aes(label = gene),
    size = 2.5, fontface = "bold", color = "black", max.overlaps = Inf,
    box.padding = 0.28, point.padding = 0.14, force = 3.5, segment.color = "#555555", segment.size = 0.25, seed = 42
  ) +
  ggplot2::geom_tile(data = tile_df, ggplot2::aes(x = x, y = -ymax * 0.06, fill = cluster),
                     width = 0.92, height = ymax * 0.09, color = "#333333", linewidth = 0.3, inherit.aes = FALSE, show.legend = FALSE) +
  ggplot2::geom_text(data = tile_df, ggplot2::aes(x = x, y = -ymax * 0.06, label = cluster),
                     size = 2.8, fontface = "bold", color = "black", inherit.aes = FALSE) +
  ggplot2::scale_color_manual(values = c("No top" = "#6B95CC", "Top" = "#A63A4B"), name = NULL) +
  ggplot2::scale_fill_manual(values = tile_pal) +
  ggplot2::scale_y_continuous(limits = c(-ymax * 0.12, ymax * 1.15), breaks = scales::pretty_breaks(n = 5), expand = c(0, 0)) +
  ggplot2::scale_x_continuous(limits = c(0.45, length(cl_lvls) + 0.55), expand = c(0, 0)) +
  ggplot2::labs(title = if (!is.null(style$title)) style$title else "Multi-Cluster DEG Manhattan",
                x = NULL, y = "Average log2(fold change)") +
  ggplot2::theme_classic(base_size = 9) +
  ggplot2::theme(axis.text.x = ggplot2::element_blank(), axis.ticks.x = ggplot2::element_blank(),
                 axis.line.x = ggplot2::element_blank(), plot.title = ggplot2::element_text(face = "bold", hjust = 0.5),
                 legend.position = "top", plot.background = ggplot2::element_rect(fill = "white", color = NA))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
