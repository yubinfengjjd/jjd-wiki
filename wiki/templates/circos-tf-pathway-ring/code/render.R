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

df <- readr::read_csv(file.path(data_dir, "tf_target_ring.csv"), show_col_types = FALSE)
tfs <- unique(df$tf)
tgts <- unique(df$target)
tf_angles <- seq(pi * 0.14, pi * 0.86, length.out = length(tfs))
tgt_angles <- seq(pi * 0.05, pi * 0.95, length.out = length(tgts))
tf_df <- data.frame(tf = tfs, ang = tf_angles, x = 0.55 * cos(tf_angles), y = 0.55 * sin(tf_angles), stringsAsFactors = FALSE)
tgt_df <- data.frame(target = tgts, ang = tgt_angles, x = 1.05 * cos(tgt_angles), y = 1.05 * sin(tgt_angles),
                     deg = tgt_angles * 180 / pi, stringsAsFactors = FALSE)
tgt_df$angle_txt <- ifelse(tgt_df$deg > 90, tgt_df$deg - 180, tgt_df$deg)
tgt_df$hjust_txt <- ifelse(tgt_df$deg > 90, 1, 0)

pal_tf <- rep(c("#6B95CC", "#D96B6B", "#6BB38E", "#E6A23C", "#9B7CC4", "#5EA6A6"), length.out = length(tfs))
names(pal_tf) <- tfs

arc_rows <- list()
for (i in seq_len(nrow(df))) {
  s <- tf_df[tf_df$tf == df$tf[i], ]
  t <- tgt_df[tgt_df$target == df$target[i], ]
  u <- seq(0, 1, length.out = 25)
  bx <- (1 - u)^2 * s$x + 2 * (1 - u) * u * (0.45 * (s$x + t$x)) + u^2 * t$x
  by <- (1 - u)^2 * s$y + 2 * (1 - u) * u * (0.45 * (s$y + t$y)) + u^2 * t$y
  arc_rows[[i]] <- data.frame(edge_id = i, tf = df$tf[i], x = bx, y = by, stringsAsFactors = FALSE)
}
arc_df <- dplyr::bind_rows(arc_rows)

p <- ggplot2::ggplot() +
  ggplot2::geom_path(data = arc_df, ggplot2::aes(x = x, y = y, group = edge_id, color = tf), linewidth = 0.55, alpha = 0.65) +
  ggplot2::geom_point(data = tf_df, ggplot2::aes(x = x, y = y, fill = tf), shape = 21, size = 5.5, color = "#222222", stroke = 0.5) +
  ggplot2::geom_text(data = tf_df, ggplot2::aes(x = x, y = y - 0.11, label = tf), size = 2.8, fontface = "bold") +
  ggplot2::geom_point(data = tgt_df, ggplot2::aes(x = x, y = y), size = 2.0, color = "#334E68") +
  ggplot2::geom_text(data = tgt_df, ggplot2::aes(x = 1.13 * cos(ang), y = 1.13 * sin(ang), label = target, angle = angle_txt, hjust = hjust_txt),
                     size = 2.35, fontface = "bold", color = "#111111") +
  ggplot2::scale_color_manual(values = pal_tf, name = "TF") +
  ggplot2::scale_fill_manual(values = pal_tf, guide = "none") +
  ggplot2::coord_fixed(xlim = c(-1.45, 1.45), ylim = c(-0.18, 1.42), clip = "off") +
  ggplot2::labs(title = if (!is.null(style$title)) style$title else "TF-Target Semicircular Ring") +
  ggplot2::theme_void() +
  ggplot2::theme(plot.title = ggplot2::element_text(size = 10.5, face = "bold", hjust = 0.5, margin = margin(b = 4)),
                 legend.position = "bottom", plot.background = ggplot2::element_rect(fill = "white", color = NA))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
