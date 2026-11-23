suppressPackageStartupMessages({
  library(ggplot2); library(dplyr); library(patchwork); library(cowplot); library(readr); library(jsonlite)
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

sp <- readr::read_csv(file.path(data_dir, "visium_card_spots.csv"), show_col_types = FALSE)
spot_cols <- c("CNBP+ macrophage" = "#F4C76E", "Other myeloid" = "#8EB2DA", "Others" = "#DCEFD8")
sp$mye_spot_class <- factor(sp$mye_spot_class, levels = names(spot_cols))
sub2 <- sp %>% dplyr::filter(mye_spot_class %in% c("CNBP+ macrophage", "Other myeloid")) %>%
  dplyr::mutate(mye_spot_class = factor(mye_spot_class, levels = c("CNBP+ macrophage", "Other myeloid")))

fmt_p <- function(pv) ifelse(pv < 2.2e-16, "P < 2.2e-16", ifelse(pv < 0.001, sprintf("P = %.2e", pv), sprintf("P = %.3f", pv)))

p_hdr <- ggplot2::ggplot() +
  ggplot2::annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "#2E8B57", color = NA) +
  ggplot2::annotate("text", x = 0.5, y = 0.5, label = title_txt, color = "white", fontface = "bold", family = "serif", size = 4.0) +
  ggplot2::scale_x_continuous(expand = c(0, 0), limits = c(0, 1)) +
  ggplot2::scale_y_continuous(expand = c(0, 0), limits = c(0, 1)) +
  ggplot2::theme_void()

p_cls <- ggplot2::ggplot(sp, ggplot2::aes(x = image_col, y = -image_row, color = mye_spot_class)) +
  ggplot2::geom_point(size = 1.65, alpha = 0.92) +
  ggplot2::scale_color_manual(values = spot_cols, name = NULL) +
  ggplot2::coord_fixed() +
  ggplot2::theme_void(base_family = "serif") +
  ggplot2::theme(legend.position = "top", legend.text = ggplot2::element_text(family = "serif", face = "bold", size = 8.2)) +
  ggplot2::guides(color = ggplot2::guide_legend(override.aes = list(size = 3.2)))

mk_box <- function(col_nm, ttl) {
  pv <- suppressWarnings(stats::wilcox.test(sub2[[col_nm]] ~ sub2$mye_spot_class)$p.value)
  ggplot2::ggplot(sub2, ggplot2::aes(x = .data[[col_nm]], y = mye_spot_class, fill = mye_spot_class)) +
    ggplot2::geom_boxplot(width = 0.55, outlier.size = 0.7, linewidth = 0.55, color = "#111111") +
    ggplot2::scale_fill_manual(values = spot_cols[1:2], guide = "none") +
    ggplot2::annotate("text", x = max(sub2[[col_nm]], na.rm = TRUE) * 0.98, y = 1.5,
                      label = fmt_p(pv), hjust = 1, size = 2.8, fontface = "bold.italic", family = "serif") +
    ggplot2::labs(title = ttl, x = NULL, y = NULL) +
    theme_jtm_serif(base_size = 8.2) +
    ggplot2::theme(axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
                   panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.55), axis.line = ggplot2::element_blank())
}

mk_sp_grad <- function(col_nm, ttl, hi_col) {
  ggplot2::ggplot(sp, ggplot2::aes(x = image_col, y = -image_row, color = .data[[col_nm]])) +
    ggplot2::geom_point(size = 1.55, alpha = 0.92) +
    ggplot2::scale_color_gradientn(colours = c("#F7F7F7", hi_col), name = NULL) +
    ggplot2::coord_fixed() +
    ggplot2::labs(title = ttl) +
    ggplot2::theme_void(base_family = "serif") +
    ggplot2::theme(plot.title = ggplot2::element_text(family = "serif", face = "bold", size = 9.0, hjust = 0.5),
                   panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.55),
                   legend.key.height = ggplot2::unit(0.45, "cm"), legend.key.width = ggplot2::unit(0.24, "cm"),
                   legend.text = ggplot2::element_text(family = "serif", size = 7.2))
}

mk_rain <- function(col_nm) {
  pv <- suppressWarnings(stats::wilcox.test(sub2[[col_nm]] ~ sub2$mye_spot_class)$p.value)
  ann_df <- data.frame(
    mye_spot_class = factor("CNBP+ macrophage", levels = c("CNBP+ macrophage", "Other myeloid")),
    x = min(sub2[[col_nm]], na.rm = TRUE),
    lbl = fmt_p(pv)
  )
  ggplot2::ggplot(sub2, ggplot2::aes(x = .data[[col_nm]], fill = mye_spot_class)) +
    ggplot2::geom_density(alpha = 0.72, color = "#111111", linewidth = 0.45) +
    ggplot2::facet_wrap(~ mye_spot_class, ncol = 1, scales = "free_y") +
    ggplot2::scale_fill_manual(values = spot_cols[1:2], guide = "none") +
    ggplot2::geom_text(data = ann_df, ggplot2::aes(x = x, y = Inf, label = lbl),
                       inherit.aes = FALSE, vjust = 1.4, hjust = 0, size = 2.8, fontface = "bold.italic", family = "serif") +
    ggplot2::labs(x = NULL, y = NULL) +
    theme_jtm_serif(base_size = 7.8) +
    ggplot2::theme(strip.text = ggplot2::element_blank(), strip.background = ggplot2::element_blank(),
                   axis.text.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
                   panel.border = ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.50), axis.line = ggplot2::element_blank())
}

top_blk <- cowplot::plot_grid(p_cls, cowplot::plot_grid(mk_box("MYC", "MYC expression"), mk_box("ENO1", "ENO1 expression"), ncol = 1), nrow = 1, rel_widths = c(0.58, 0.42))
mid_blk <- cowplot::plot_grid(mk_sp_grad("ssGSEA_Glucose_metabolism", "Glucose metabolism", "#9E2A2B"),
                              mk_sp_grad("ssGSEA_Pyruvate_metabolism", "Pyruvate metabolism", "#2C5E9E"), nrow = 1)
bot_blk <- cowplot::plot_grid(mk_rain("ssGSEA_Glucose_metabolism"), mk_rain("ssGSEA_Pyruvate_metabolism"), nrow = 1)

p <- cowplot::plot_grid(p_hdr, top_blk, mid_blk, bot_blk, ncol = 1, rel_heights = c(0.06, 0.36, 0.36, 0.22)) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", color = "#2E8B57", linewidth = 0.9))


ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
