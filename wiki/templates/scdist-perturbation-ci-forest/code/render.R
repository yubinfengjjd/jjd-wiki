#!/usr/bin/env Rscript
# ==============================================================================
# Template: scdist-perturbation-ci-forest (Iron Law 7 Gold)
# Interface: subgroup-effect-table (label, estimate, lower, upper, [p])
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(scales)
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

csv_path <- file.path(data_dir, "subgroup-effect-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("label", "estimate", "lower", "upper") %in% colnames(df)))
df <- df %>%
  dplyr::filter(is.finite(as.numeric(estimate)), is.finite(as.numeric(lower)), is.finite(as.numeric(upper))) %>%
  dplyr::mutate(
    label    = as.character(label),
    estimate = as.numeric(estimate),
    lower    = as.numeric(lower),
    upper    = as.numeric(upper),
    p_lbl    = if ("p" %in% colnames(.)) ifelse(is.na(p), "", as.character(p)) else ""
  )
stopifnot(nrow(df) >= 2L)

df <- df %>% dplyr::arrange(estimate)
ord <- unique(df$label)
df$label_f <- factor(df$label, levels = ord)

hi_rows <- if (!is.null(style$highlight_rows)) unlist(style$highlight_rows) else character(0)
base_pal <- c("#B22234", "#2C5282", "#7E57C2", "#88A0B8", "#D97B48", "#2E7D5B",
              "#E6B84D", "#C04851", "#A6CE75", "#7A2036", "#4A9AB5", "#9B9B9B")
pal_map <- setNames(rep(base_pal, length.out = length(ord)), ord)

make_sup_expr <- function(nms, bold_target = character(0)) {
  out <- vector("list", length(nms))
  for (i in seq_along(nms)) {
    nm <- nms[i]
    is_hi <- nm %in% bold_target
    if (grepl("\\+", nm)) {
      parts <- strsplit(nm, "\\+", fixed = FALSE)[[1]]
      p1 <- parts[1]
      p2 <- if (length(parts) >= 2) trimws(paste(parts[-1], collapse = "+")) else ""
      txt <- if (nzchar(p2)) sprintf('"%s"^"+"*" %s"', p1, p2) else sprintf('"%s"^"+"', p1)
      out[[i]] <- parse(text = if (is_hi) paste0("bolditalic(", txt, ")") else txt)[[1]]
    } else {
      txt <- sprintf('"%s"', gsub('"', "'", nm, fixed = TRUE))
      out[[i]] <- parse(text = if (is_hi) paste0("bolditalic(", txt, ")") else txt)[[1]]
    }
  }
  as.expression(out)
}

y_expr <- make_sup_expr(ord, bold_target = hi_rows)
y_cols <- ifelse(ord %in% hi_rows, "#96090D", "#111111")

xmin_v <- min(0, min(df$lower, na.rm = TRUE))
xmax_v <- max(df$upper, na.rm = TRUE)
span_x <- max(1e-3, xmax_v - xmin_v)
ref_x  <- if (!is.null(style$ref_line)) as.numeric(style$ref_line) else 0
fmt_minus <- function(x) gsub("-", "\u2212", format(x, trim = TRUE, scientific = FALSE))

nr <- length(ord)
max_ch <- max(nchar(ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(3.2, min(7.0, 2.0 + max_ch * 0.085))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(4.2, min(9.5, 1.3 + nr * 0.30))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
y_fs <- max(6.4, min(8.6, 8.4 - max(0, nr - 11) * 0.14 - max(0, max_ch - 14) * 0.08))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL
x_lab <- if (!is.null(style$xlab) && nzchar(as.character(style$xlab))) as.character(style$xlab) else "Dist."

p <- ggplot2::ggplot(df, ggplot2::aes(x = estimate, y = label_f)) +
  ggplot2::geom_hline(yintercept = seq_len(nr), colour = "#D5D9DF", linewidth = 0.45, linetype = "dashed") +
  ggplot2::geom_vline(xintercept = ref_x, colour = "#222222", linewidth = 0.55, linetype = "dotted") +
  ggplot2::geom_errorbarh(
    ggplot2::aes(xmin = lower, xmax = upper, colour = label_f),
    height = 0.0, linewidth = 1.05, show.legend = FALSE
  ) +
  ggplot2::geom_point(
    ggplot2::aes(fill = label_f),
    shape = 21, size = 3.2, colour = "#111111", stroke = 0.55, show.legend = FALSE
  ) +
  ggplot2::geom_text(
    ggplot2::aes(x = upper + span_x * 0.04, label = p_lbl),
    hjust = 0, size = 2.55, fontface = "italic", colour = "#111111"
  ) +
  ggplot2::scale_fill_manual(values = pal_map) +
  ggplot2::scale_colour_manual(values = pal_map) +
  ggplot2::scale_y_discrete(labels = y_expr) +
  ggplot2::scale_x_continuous(
    limits = c(xmin_v - span_x * 0.06, xmax_v + span_x * 0.28),
    breaks = scales::pretty_breaks(n = 4),
    labels = fmt_minus,
    expand = c(0.02, 0)
  ) +
  ggplot2::labs(title = title_txt, x = x_lab, y = NULL) +
  ggplot2::theme_classic(base_size = 8.4, base_family = "sans") +
  ggplot2::theme(
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    panel.border     = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.85),
    axis.line        = ggplot2::element_blank(),
    axis.ticks       = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
    plot.title       = ggplot2::element_text(size = 9.0, face = "bold.italic", colour = "#111111", hjust = 0.5),
    axis.text.y      = ggplot2::element_text(size = y_fs, colour = y_cols),
    axis.text.x      = ggplot2::element_text(size = 7.6, colour = "#111111"),
    axis.title.x     = ggplot2::element_text(size = 8.4, face = "bold", colour = "#111111"),
    plot.margin      = ggplot2::margin(8, 8, 6, 6)
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
