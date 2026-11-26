suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(jsonlite)
  library(scales)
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
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 6.4
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 13.6
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L
title_txt <- if (!is.null(style$title)) as.character(style$title) else "111 ML Model Combinations · Multi-Cohort AUC"

m111_df <- readr::read_csv(file.path(data_dir, "ml_111_auc.csv"), show_col_types = FALSE)
stopifnot(
  nrow(m111_df) >= 5,
  all(is.finite(m111_df$auc_train)),
  all(is.finite(m111_df$auc_tcga_test)),
  all(is.finite(m111_df$auc_mean_train_test_meta_batch)),
  stats::sd(m111_df$auc_tcga_test) > 0
)

m111_ord <- m111_df %>%
  dplyr::arrange(dplyr::desc(auc_mean_train_test_meta_batch)) %>%
  dplyr::mutate(
    model_f = factor(model, levels = rev(model)),
    y_idx   = rev(seq_len(dplyr::n()))
  )

n_mod <- nrow(m111_ord)
hm_long <- m111_ord %>%
  dplyr::select(
    model_f, y_idx,
    `Train`   = auc_train,
    `Test`    = auc_tcga_test,
    `Meta(B)` = auc_meta_batch_combat_unlabeled,
    `Meta(F)` = auc_meta_frozen_single_sample,
    `OOF`     = auc_nested_oof
  ) %>%
  tidyr::pivot_longer(-c(model_f, y_idx), names_to = "cohort", values_to = "auc") %>%
  dplyr::mutate(
    cohort  = factor(cohort, levels = c("Train", "Test", "Meta(B)", "Meta(F)", "OOF")),
    txt_col = ifelse(auc < 0.46 | auc >= 0.95, "#FFFFFF", "#111111")
  )

top_strip_b <- data.frame(
  cohort = factor(c("Train", "Test", "Meta(B)", "Meta(F)", "OOF"),
                  levels = c("Train", "Test", "Meta(B)", "Meta(F)", "OOF")),
  y_bar  = n_mod + 1.6,
  col    = c("#EDAB9D", "#94C1D0", "#B1DB87", "#41A2A2", "#668BAB")
)
y_lims_b <- c(0.4, n_mod + 2.8)

theme_npj_base <- function(base_size = 6.2) {
  ggplot2::theme_classic(base_size = base_size, base_family = "sans") +
    ggplot2::theme(
      plot.background  = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line        = ggplot2::element_line(colour = "#222222", linewidth = 0.4),
      axis.ticks       = ggplot2::element_line(colour = "#222222", linewidth = 0.35),
      axis.text        = ggplot2::element_text(colour = "#1A1A1A"),
      legend.background = ggplot2::element_blank()
    )
}

p_hm <- ggplot2::ggplot(hm_long, ggplot2::aes(x = cohort, y = y_idx)) +
  ggplot2::geom_tile(ggplot2::aes(fill = auc), colour = "white", linewidth = 0.14) +
  ggplot2::geom_text(ggplot2::aes(label = sprintf("%.3f", auc), colour = I(txt_col)), size = 1.45) +
  ggplot2::geom_tile(data = top_strip_b, ggplot2::aes(x = cohort, y = y_bar, fill = NULL),
                     fill = top_strip_b$col, height = 2.0, colour = "white", linewidth = 0.4, inherit.aes = FALSE) +
  ggplot2::geom_text(data = top_strip_b, ggplot2::aes(x = cohort, y = y_bar, label = cohort),
                     size = 1.9, fontface = "bold", colour = "#111111", inherit.aes = FALSE) +
  ggplot2::scale_fill_gradientn(
    name = "AUC (0.50* = random)",
    colors = c("#173B66", "#3A6EA5", "#81B3D3", "#F5F5F5", "#EDAB9D", "#CB5847"),
    values = scales::rescale(c(0.25, 0.42, 0.50, 0.70, 0.85, 1.00), from = c(0.25, 1.00)),
    limits = c(0.25, 1.00),
    breaks = c(0.25, 0.50, 0.75, 1.00),
    labels = c("0.25", "0.50*", "0.75", "1.00")
  ) +
  ggplot2::scale_x_discrete(expand = c(0, 0)) +
  ggplot2::scale_y_continuous(breaks = m111_ord$y_idx, labels = as.character(m111_ord$model),
                              limits = y_lims_b, expand = c(0, 0)) +
  ggplot2::guides(fill = ggplot2::guide_colorbar(barwidth = grid::unit(3.6, "cm"), barheight = grid::unit(0.24, "cm"),
                                                 title.position = "top", title.hjust = 0.5)) +
  ggplot2::labs(x = "Cohort Track", y = NULL) +
  theme_npj_base(base_size = 6.2) +
  ggplot2::theme(
    axis.line = ggplot2::element_blank(), axis.ticks = ggplot2::element_blank(),
    axis.title.x = ggplot2::element_text(size = 6.2),
    axis.text.x = ggplot2::element_blank(),
    axis.text.y = ggplot2::element_text(size = 4.3, colour = "#111111", margin = ggplot2::margin(r = 2)),
    legend.position = "bottom",
    legend.title = ggplot2::element_text(size = 6.0, face = "bold", margin = ggplot2::margin(b = 2)),
    legend.text = ggplot2::element_text(size = 5.4, margin = ggplot2::margin(t = 2)),
    legend.margin = ggplot2::margin(t = 3, b = 1),
    plot.margin = ggplot2::margin(2, 1, 4, 4)
  )

p_bar <- ggplot2::ggplot(m111_ord, ggplot2::aes(x = auc_mean_train_test_meta_batch, y = y_idx)) +
  ggplot2::geom_col(fill = "#4682B4", width = 0.78, orientation = "y") +
  ggplot2::geom_text(ggplot2::aes(label = sprintf("%.3f", auc_mean_train_test_meta_batch)),
                     hjust = -0.08, size = 1.4, colour = "#1A1A1A") +
  ggplot2::scale_x_continuous(limits = c(0, 1.08), breaks = c(0, 0.4, 0.8), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = y_lims_b, expand = c(0, 0)) +
  ggplot2::labs(x = "Mean AUC (Expl.)", y = NULL) +
  theme_npj_base(base_size = 6.2) +
  ggplot2::theme(
    axis.line.y = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(), axis.text.y = ggplot2::element_blank(),
    axis.text.x = ggplot2::element_text(size = 5.4),
    axis.title.x = ggplot2::element_text(size = 6.2),
    plot.margin = ggplot2::margin(2, 6, 4, 0)
  )

p_hdr <- ggplot2::ggplot() +
  ggplot2::annotate("text", x = 0.5, y = 0.5, label = title_txt,
                    size = 2.8, fontface = "bold", colour = "#111111") +
  ggplot2::theme_void() + ggplot2::theme(plot.margin = ggplot2::margin(4, 2, 2, 2))

body_grid <- cowplot::plot_grid(p_hm, p_bar, nrow = 1, align = "h", axis = "tb", rel_widths = c(0.76, 0.24))
p_final <- cowplot::plot_grid(p_hdr, body_grid, ncol = 1, rel_heights = c(0.03, 0.97))

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
