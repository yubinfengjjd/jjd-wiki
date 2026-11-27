#!/usr/bin/env Rscript
# ==============================================================================
# Template: borderless-violin-pointrange (Iron Law 7 Gold)
# Interface: render-grouped-values (celltype, group, value)
# Borderless pure-fill violins + internal black mean±SD pointrange + exact top medians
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

csv_path <- file.path(data_dir, "render-grouped-values.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("celltype", "group", "value") %in% colnames(df)))
df$celltype <- as.character(df$celltype)
df$group    <- as.character(df$group)
df$value    <- as.numeric(df$value)
df <- df[is.finite(df$value), , drop = FALSE]
stopifnot(nrow(df) >= 3L)

# Use celltype as primary x-axis (or group when celltype has only 1 level and group has multiple)
x_col <- if (length(unique(df$celltype)) >= 2L) "celltype" else "group"
df$ident <- as.character(df[[x_col]])

stat_df <- df %>%
  dplyr::group_by(ident) %>%
  dplyr::summarise(
    med = stats::median(value, na.rm = TRUE),
    mn  = mean(value, na.rm = TRUE),
    sd  = stats::sd(value, na.rm = TRUE),
    n   = dplyr::n(),
    .groups = "drop"
  ) %>%
  dplyr::mutate(sd = ifelse(is.na(sd), 0, sd))

grp_ord <- if (!is.null(style$group_levels) && length(style$group_levels) > 0L) {
  unlist(style$group_levels)
} else {
  stat_df$ident[order(stat_df$med)]
}
df$ident      <- factor(df$ident, levels = grp_ord)
stat_df$ident <- factor(stat_df$ident, levels = grp_ord)

# Safely handle zero-variance groups ONLY for violin KDE so geom_violin never drops or warns
v_span <- diff(range(df$value, na.rm = TRUE))
eps <- if (is.finite(v_span) && v_span > 0) v_span * 1e-4 else 1e-4
set.seed(1L)
vln_df <- df %>%
  dplyr::group_by(ident) %>%
  dplyr::mutate(
    is_const = (stats::sd(value, na.rm = TRUE) < 1e-10) | is.na(stats::sd(value, na.rm = TRUE)),
    val_kde  = ifelse(is_const, value + seq(-eps, eps, length.out = dplyr::n()), value)
  ) %>%
  dplyr::ungroup()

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
      txt <- sprintf('"%s"', gsub("-", "\u2212", gsub('"', "'", nm, fixed = TRUE), fixed = TRUE))
      out[[i]] <- parse(text = if (is_hi) paste0("bolditalic(", txt, ")") else txt)[[1]]
    }
  }
  as.expression(out)
}

hi_groups <- if (!is.null(style$highlight_groups)) unlist(style$highlight_groups) else character(0)
base_pal <- c("#366C8E", "#2D4F85", "#6B7C93", "#7AA6C2", "#59A17A", "#B2DB87", "#D9822B", "#C4503F", "#7E57C2", "#4A9AB5")
pal_map  <- setNames(rep(base_pal, length.out = length(grp_ord)), grp_ord)
x_expr   <- make_sup_expr(grp_ord, bold_target = hi_groups)
x_cols   <- ifelse(grp_ord %in% hi_groups, "#96090D", "#111111")

yr <- range(c(df$value, stat_df$mn - stat_df$sd, stat_df$mn + stat_df$sd), na.rm = TRUE)
yspan <- max(1e-4, diff(yr))
y_top_lbl <- yr[2] + yspan * 0.08
y_lim_hi  <- yr[2] + yspan * 0.17
y_lim_lo  <- yr[1] - yspan * 0.04
fmt_minus <- function(x) gsub("-", "\u2212", format(round(x, 2), trim = TRUE, scientific = FALSE))

ng <- length(grp_ord)
max_ch <- max(nchar(grp_ord))
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(4.2, min(10.0, 1.5 + ng * 0.62))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.8, min(7.0, 2.8 + max_ch * 0.055))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
x_fs <- max(6.4, min(8.6, 8.2 - max(0, max_ch - 14) * 0.08))
title_txt <- if (!is.null(style$title) && nzchar(as.character(style$title))) as.character(style$title) else NULL
y_lab <- if (!is.null(style$ylab) && nzchar(as.character(style$ylab))) as.character(style$ylab) else "Score"

p <- ggplot2::ggplot(vln_df, ggplot2::aes(x = ident, y = val_kde, fill = ident)) +
  ggplot2::geom_violin(trim = TRUE, scale = "width", width = 0.80, colour = NA, alpha = 0.94) +
  ggplot2::geom_linerange(
    data = stat_df,
    ggplot2::aes(x = ident, ymin = pmax(yr[1], mn - sd), ymax = mn + sd),
    inherit.aes = FALSE, colour = "#111111", linewidth = 0.72
  ) +
  ggplot2::geom_point(
    data = stat_df,
    ggplot2::aes(x = ident, y = mn),
    inherit.aes = FALSE, colour = "#111111", size = 2.0, shape = 16
  ) +
  ggplot2::geom_text(
    data = stat_df,
    ggplot2::aes(x = ident, y = y_top_lbl, label = fmt_minus(med)),
    inherit.aes = FALSE, size = 2.35, colour = "#111111"
  ) +
  ggplot2::scale_fill_manual(values = pal_map) +
  ggplot2::scale_x_discrete(labels = x_expr) +
  ggplot2::scale_y_continuous(limits = c(y_lim_lo, y_lim_hi), breaks = scales::pretty_breaks(n = 5), labels = fmt_minus, expand = c(0.01, 0)) +
  ggplot2::labs(title = title_txt, x = NULL, y = y_lab) +
  ggplot2::theme_classic(base_size = 8.4, base_family = "sans") +
  ggplot2::theme(
    plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
    panel.background = ggplot2::element_rect(fill = "white", colour = NA),
    axis.line        = ggplot2::element_line(colour = "#111111", linewidth = 0.65),
    axis.ticks       = ggplot2::element_line(colour = "#111111", linewidth = 0.55),
    legend.position  = "none",
    plot.title       = ggplot2::element_text(size = 9.2, face = "bold", colour = "#111111", hjust = 0.5),
    axis.text.x      = ggplot2::element_text(angle = 38, hjust = 1, size = x_fs, colour = x_cols),
    axis.text.y      = ggplot2::element_text(size = 7.8, colour = "#111111"),
    axis.title.y     = ggplot2::element_text(size = 8.6, face = "bold", colour = "#111111"),
    plot.margin      = ggplot2::margin(8, 8, 6, max(8, round(max_ch * 1.15)))
  )

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
