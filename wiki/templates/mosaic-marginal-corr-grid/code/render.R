suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(cowplot); library(scales); library(readr); library(jsonlite)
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

df <- readr::read_csv(file.path(data_dir, "tf_metabolism_cells.csv"), show_col_types = FALSE)
subtypes <- unique(as.character(df$subtype))
st_cols <- setNames(rep(c("#A9D18E", "#5A9D5A", "#77B377", "#67A9CF", "#F4B183", "#E6C74E", "#8FAADC", "#C5B0D5", "#F2A2A2", "#4B74B2"), length.out = length(subtypes)), subtypes)

fmt_p <- function(pv) {
  if (!is.finite(pv)) return("P = NA")
  if (pv < 2.2e-16) return("P < 2.2e-16")
  if (pv < 0.001) return(sprintf("P = %.2e", pv))
  sprintf("P = %.3f", pv)
}

make_mosaic <- function(xcol, ycol, xlab = NULL, ylab = NULL, show_x = FALSE, show_y = FALSE) {
  ct <- suppressWarnings(stats::cor.test(df[[xcol]], df[[ycol]], method = "spearman"))
  ann <- sprintf("R = %.2f, %s", as.numeric(ct$estimate), fmt_p(ct$p.value))
  xr <- range(df[[xcol]], na.rm = TRUE); yr <- range(df[[ycol]], na.rm = TRUE)
  nb <- 22L
  xb <- seq(xr[1], xr[2], length.out = nb + 1L); yb <- seq(yr[1], yr[2], length.out = nb + 1L)
  dxb <- xb[2] - xb[1]; dyb <- yb[2] - yb[1]
  bdf <- df %>%
    dplyr::mutate(
      bx = pmin(nb, pmax(1L, findInterval(.data[[xcol]], xb, rightmost.closed = TRUE))),
      by = pmin(nb, pmax(1L, findInterval(.data[[ycol]], yb, rightmost.closed = TRUE)))
    ) %>%
    dplyr::count(bx, by, subtype) %>%
    dplyr::group_by(bx, by) %>%
    dplyr::summarise(dom_st = subtype[which.max(n)], n_tot = sum(n), .groups = "drop") %>%
    dplyr::mutate(xc = xb[bx] + 0.5 * dxb, yc = yb[by] + 0.5 * dyb,
                  alp = scales::rescale(log1p(n_tot), to = c(0.32, 0.88)))
  ggplot2::ggplot() +
    ggplot2::geom_tile(data = bdf, ggplot2::aes(x = xc, y = yc, fill = dom_st, alpha = alp), width = dxb * 0.98, height = dyb * 0.98) +
    ggplot2::geom_smooth(data = df, ggplot2::aes(x = .data[[xcol]], y = .data[[ycol]]), method = "lm", se = FALSE, color = "#111111", linewidth = 0.8) +
    ggplot2::scale_fill_manual(values = st_cols, guide = "none") +
    ggplot2::scale_alpha_identity() +
    ggplot2::annotate("text", x = xr[1], y = yr[2] * 0.97, label = ann, hjust = 0, vjust = 1, size = 2.8, fontface = "bold.italic", family = "serif") +
    ggplot2::labs(x = if (show_x) xlab else NULL, y = if (show_y) ylab else NULL) +
    theme_jtm_serif(base_size = 8.2) +
    ggplot2::theme(
      panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.60),
      axis.line = ggplot2::element_blank(),
      axis.text.x = if (show_x) ggplot2::element_text(size = 7.4) else ggplot2::element_blank(),
      axis.ticks.x = if (show_x) ggplot2::element_line() else ggplot2::element_blank(),
      axis.text.y = if (show_y) ggplot2::element_text(size = 7.4) else ggplot2::element_blank(),
      axis.ticks.y = if (show_y) ggplot2::element_line() else ggplot2::element_blank(),
      plot.margin = ggplot2::margin(2, 2, 2, 2)
    )
}

mk_top <- function(xcol) {
  ggplot2::ggplot(df, ggplot2::aes(x = .data[[xcol]], color = subtype, fill = subtype)) +
    ggplot2::geom_density(alpha = 0.25, linewidth = 0.45) +
    ggplot2::scale_color_manual(values = st_cols, guide = "none") +
    ggplot2::scale_fill_manual(values = st_cols, guide = "none") +
    ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(2, 2, 0, 2))
}
mk_right <- function(ycol) {
  ggplot2::ggplot(df, ggplot2::aes(x = .data[[ycol]], color = subtype, fill = subtype)) +
    ggplot2::geom_density(alpha = 0.25, linewidth = 0.45) + ggplot2::coord_flip() +
    ggplot2::scale_color_manual(values = st_cols, guide = "none") +
    ggplot2::scale_fill_manual(values = st_cols, guide = "none") +
    ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(2, 2, 2, 0))
}

blank_p <- ggplot2::ggplot() + ggplot2::theme_void()
leg_p <- ggplot2::ggplot(data.frame(y = rev(seq_along(subtypes)), st = factor(subtypes, levels = subtypes)),
                         ggplot2::aes(x = 0.08, y = y, color = st)) +
  ggplot2::geom_point(size = 2.8) +
  ggplot2::geom_text(ggplot2::aes(x = 0.16, label = st), hjust = 0, size = 2.6, fontface = "bold", family = "serif", color = "black") +
  ggplot2::scale_color_manual(values = st_cols, guide = "none") +
  ggplot2::coord_cartesian(xlim = c(0, 1.35), ylim = c(0.4, length(subtypes) + 0.6), clip = "off") +
  ggplot2::theme_void(base_family = "serif")

row0 <- cowplot::plot_grid(mk_top("Glucose_metabolism"), mk_top("Pyruvate_metabolism"), mk_top("Lactate_metabolic_process"), blank_p, nrow = 1, rel_widths = c(1, 1, 1, 0.35))
row1 <- cowplot::plot_grid(make_mosaic("Glucose_metabolism", "ZNF513_activity", ylab = "RFX5 / ZNF513", show_y = TRUE),
                           make_mosaic("Pyruvate_metabolism", "ZNF513_activity"),
                           make_mosaic("Lactate_metabolic_process", "ZNF513_activity"),
                           mk_right("ZNF513_activity"), nrow = 1, rel_widths = c(1, 1, 1, 0.35))
row2 <- cowplot::plot_grid(make_mosaic("Glucose_metabolism", "MYC_activity", xlab = "Glucose metabolism", ylab = "MYC", show_x = TRUE, show_y = TRUE),
                           make_mosaic("Pyruvate_metabolism", "MYC_activity", xlab = "Pyruvate metabolism", show_x = TRUE),
                           make_mosaic("Lactate_metabolic_process", "MYC_activity", xlab = "Lactate metabolic process", show_x = TRUE),
                           mk_right("MYC_activity"), nrow = 1, rel_widths = c(1, 1, 1, 0.35))
grid_m <- cowplot::plot_grid(row0, row1, row2, ncol = 1, rel_heights = c(0.24, 0.95, 1.05))
body_p <- cowplot::plot_grid(grid_m, leg_p, nrow = 1, rel_widths = c(0.79, 0.21))
hdr_p <- cowplot::ggdraw() + cowplot::draw_label(title_txt, fontface = "bold", fontfamily = "serif", size = 11.5)
p <- cowplot::plot_grid(hdr_p, body_p, ncol = 1, rel_heights = c(0.08, 0.92)) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", color = NA))


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
