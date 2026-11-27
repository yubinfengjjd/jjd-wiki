suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(jsonlite)
  library(cowplot)
  library(grid)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 12.0
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 7.25
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

sens_path <- if (file.exists(file.path(data_dir, "nmf-k-sensitivity-metrics.csv"))) {
  file.path(data_dir, "nmf-k-sensitivity-metrics.csv")
} else {
  file.path(data_dir, "nmp_sensitivity.csv")
}
raw_df <- readr::read_csv(sens_path, show_col_types = FALSE)

# Support both nmf-k-sensitivity-metrics long table (k_nmp, mp_id, metric, value) and wide table (nMP + metric cols)
if (all(c("metric", "value") %in% colnames(raw_df))) {
  kcol <- if ("k_nmp" %in% colnames(raw_df)) "k_nmp" else "nMP"
  long_df <- raw_df %>%
    dplyr::transmute(k_val = as.integer(.data[[kcol]]), metric = as.character(metric), value = as.numeric(value))
  metric_order <- unique(long_df$metric)
} else {
  kcol <- if ("nMP" %in% colnames(raw_df)) "nMP" else "k_nmp"
  m_cols <- setdiff(colnames(raw_df), c(kcol, "mp_id", "MP", "program"))
  long_df <- raw_df %>%
    tidyr::pivot_longer(dplyr::all_of(m_cols), names_to = "metric", values_to = "value") %>%
    dplyr::transmute(k_val = as.integer(.data[[kcol]]), metric = as.character(metric), value = as.numeric(value))
  metric_order <- m_cols
}
stopifnot(nrow(long_df) >= 6L, all(is.finite(long_df$value)))

k_lvls <- as.character(sort(unique(long_df$k_val)))
long_df$k_f <- factor(as.character(long_df$k_val), levels = k_lvls)

meta_map <- list(
  sample_coverage        = list(ttl = "Sample coverage",                   ylab = "Sample coverage",        stroke = "#68737E", fill = "#D6DBE0", ylims = c(0, 1.04), breaks = seq(0, 1, 0.25)),
  silhouette             = list(ttl = "Average silhouette width",          ylab = "Silhouette width",       stroke = "#DF9046", fill = "#F3D3B3", ylims = c(0, 1.04), breaks = seq(0, 1, 0.25)),
  within_similarity      = list(ttl = "Within-metaprogram similarity",     ylab = "Mean cosine similarity", stroke = "#2DB1DC", fill = "#C3E9F4", ylims = c(0, 1.04), breaks = seq(0, 1, 0.25)),
  n_consensus_genes      = list(ttl = "Number of consensus genes",         ylab = "Number of genes",        stroke = "#C26F6D", fill = "#EACECE", ylims = NULL, breaks = NULL),
  n_constituent_programs = list(ttl = "Number of constituent NMF programs", ylab = "Number of programs",    stroke = "#69A68B", fill = "#C4DFD2", ylims = NULL, breaks = NULL)
)
fallback_strokes <- c("#68737E", "#DF9046", "#2DB1DC", "#C26F6D", "#69A68B", "#7B619B")
fallback_fills   <- c("#D6DBE0", "#F3D3B3", "#C3E9F4", "#EACECE", "#C4DFD2", "#DDD4E8")

wrap_lbl <- function(s, width = 34L) paste(strwrap(s, width = width), collapse = "\n")

make_panel <- function(m_name, idx) {
  sub <- long_df %>% dplyr::filter(metric == m_name)
  med_df <- sub %>% dplyr::group_by(k_f) %>% dplyr::summarise(med = stats::median(value, na.rm = TRUE), .groups = "drop")
  cfg <- meta_map[[m_name]]
  if (is.null(cfg)) {
    k_i <- ((idx - 1L) %% length(fallback_strokes)) + 1L
    cfg <- list(ttl = wrap_lbl(gsub("_", " ", m_name), 30L), ylab = wrap_lbl(gsub("_", " ", m_name), 22L),
                stroke = fallback_strokes[k_i], fill = fallback_fills[k_i], ylims = NULL, breaks = NULL)
  }
  set.seed(42L)
  p <- ggplot2::ggplot(sub, ggplot2::aes(x = k_f, y = value)) +
    ggplot2::geom_boxplot(width = 0.56, fill = cfg$fill, colour = cfg$stroke, linewidth = 0.68, outlier.shape = NA) +
    ggplot2::geom_jitter(width = 0.14, height = 0, shape = 21, fill = "white",
                         colour = cfg$stroke, size = 1.95, stroke = 0.65, alpha = 0.92) +
    ggplot2::geom_point(data = med_df, ggplot2::aes(x = k_f, y = med),
                        inherit.aes = FALSE, shape = 18, size = 3.2, colour = "#111111") +
    ggplot2::labs(title = cfg$ttl, x = "Number of consensus metaprograms (nMP)", y = cfg$ylab) +
    ggplot2::theme_classic(base_size = 11.2, base_family = "sans") +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
      axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.72),
      axis.ticks.length = grid::unit(3.5, "pt"),
      plot.title        = ggplot2::element_text(size = 12.2, face = "plain", colour = "#111111", hjust = 0.0, margin = ggplot2::margin(b = 6)),
      axis.title.x      = ggplot2::element_text(size = 10.4, colour = "#111111", margin = ggplot2::margin(t = 5)),
      axis.title.y      = ggplot2::element_text(size = 10.6, colour = "#111111", margin = ggplot2::margin(r = 5)),
      axis.text         = ggplot2::element_text(size = 9.6, colour = "#111111"),
      plot.margin       = ggplot2::margin(14, 10, 8, 10)
    )
  if (!is.null(cfg$breaks)) p <- p + ggplot2::scale_y_continuous(breaks = cfg$breaks)
  if (!is.null(cfg$ylims))  p <- p + ggplot2::coord_cartesian(ylim = cfg$ylims)
  p
}

panels <- lapply(seq_along(metric_order), function(i) make_panel(metric_order[i], i))
n_col <- min(3L, length(panels))
n_row <- ceiling(length(panels) / n_col)
while (length(panels) < n_col * n_row) panels <- c(panels, list(NULL))
p_final <- cowplot::plot_grid(plotlist = panels, ncol = n_col, nrow = n_row, align = "hv")

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
