suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(ggridges); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "aucell_ridgeline_scores.csv"), show_col_types = FALSE)
ord <- df %>% dplyr::group_by(subtype) %>% dplyr::summarise(m = stats::median(score, na.rm = TRUE), .groups = "drop") %>%
  dplyr::arrange(m) %>% dplyr::pull(subtype)
df$subtype <- factor(df$subtype, levels = ord)
kw_p <- suppressWarnings(stats::kruskal.test(score ~ subtype, data = df)$p.value)
plbl <- ifelse(kw_p < 2.2e-16, "P < 2.2e-16", sprintf("P = %.2e", kw_p))
ref_med <- stats::median(df$score[df$subtype == tail(ord, 1)], na.rm = TRUE)

p <- ggplot2::ggplot(df, ggplot2::aes(x = score, y = subtype, fill = ggplot2::after_stat(ndensity))) +
  ggridges::geom_density_ridges_gradient(scale = 1.55, rel_min_height = 0.01, color = "#111111", linewidth = 0.48) +
  ggplot2::geom_vline(xintercept = ref_med, linetype = "dashed", color = "#C82333", linewidth = 0.72) +
  ggplot2::annotate("text", x = min(df$score, na.rm = TRUE) + 0.02 * diff(range(df$score, na.rm = TRUE)),
                    y = length(ord) + 0.75, hjust = 0,
                    label = plbl, size = 3.4, fontface = "bold.italic", family = "serif") +
  ggplot2::scale_fill_gradientn(
    colours = c("#2B5B84", "#4BA3C3", "#A9D18E", "#FDE74C", "#F48C06", "#C82333"),
    name = "Cell density", breaks = c(0.05, 0.95), labels = c("Low", "High")
  ) +
  ggplot2::labs(title = title_txt, x = "AUCell score", y = NULL) +
  theme_jtm_serif(base_size = 9.2) +
  ggplot2::theme(legend.position = "bottom", legend.key.width = ggplot2::unit(1.4, "cm"),
                 legend.key.height = ggplot2::unit(0.28, "cm"))


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
