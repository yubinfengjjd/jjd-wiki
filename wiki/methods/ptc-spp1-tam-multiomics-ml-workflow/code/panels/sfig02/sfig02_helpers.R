#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 2 Shared Helpers (Iron Law 7 Pure Canvas · 1.67x Optical Scale)
# Sensitivity analysis of consensus metaprograms (nMP = 4..12)
# ==============================================================================

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
})

s2_load_data <- function() {
  sens_df <- data.table::fread(file.path(DATA_DIR, "fig02", "sfig02_nmp_sensitivity.tsv"), data.table = FALSE)
  stopifnot(
    nrow(sens_df) == 72L,
    all(4:12 %in% sens_df$nMP),
    all(is.finite(sens_df$sample_coverage)),
    all(is.finite(sens_df$silhouette)),
    all(is.finite(sens_df$within_similarity)),
    all(is.finite(sens_df$n_consensus_genes)),
    all(is.finite(sens_df$n_constituent_programs))
  )
  sens_df$nMP_f <- factor(as.character(sens_df$nMP), levels = as.character(4:12))
  sens_df
}

s2_build_panel <- function(col_y, title_txt, ylab_txt, stroke_col, fill_col, ylims = NULL, y_breaks = NULL) {
  sens_df <- s2_load_data()
  med_df <- sens_df %>%
    dplyr::group_by(nMP_f) %>%
    dplyr::summarise(med = stats::median(.data[[col_y]], na.rm = TRUE), .groups = "drop")

  set.seed(42L)
  p <- ggplot2::ggplot(sens_df, ggplot2::aes(x = nMP_f, y = .data[[col_y]])) +
    ggplot2::geom_boxplot(width = 0.56, fill = fill_col, colour = stroke_col,
                          linewidth = 0.68, outlier.shape = NA) +
    ggplot2::geom_jitter(width = 0.14, height = 0, shape = 21, fill = "white",
                         colour = stroke_col, size = 1.95, stroke = 0.65, alpha = 0.92) +
    ggplot2::geom_point(data = med_df, ggplot2::aes(x = nMP_f, y = med),
                        inherit.aes = FALSE, shape = 18, size = 3.2, colour = "#111111") +
    ggplot2::labs(title = title_txt, x = "Number of consensus metaprograms (nMP)", y = ylab_txt) +
    theme_npj_panel(base_size = 11.2, framed = FALSE) +
    ggplot2::theme(
      axis.line       = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
      axis.ticks      = ggplot2::element_line(colour = "#111111", linewidth = 0.72),
      axis.ticks.length = grid::unit(3.5, "pt"),
      plot.title      = ggplot2::element_text(size = 12.6, face = "plain", colour = "#111111",
                                              hjust = 0.0, margin = ggplot2::margin(b = 6)),
      axis.title.x    = ggplot2::element_text(size = 10.6, face = "plain", colour = "#111111",
                                              margin = ggplot2::margin(t = 5)),
      axis.title.y    = ggplot2::element_text(size = 10.8, face = "plain", colour = "#111111",
                                              margin = ggplot2::margin(r = 5)),
      axis.text       = ggplot2::element_text(size = 9.8, colour = "#111111"),
      plot.margin     = ggplot2::margin(14, 10, 8, 10)
    )
  if (!is.null(y_breaks)) {
    p <- p + ggplot2::scale_y_continuous(breaks = y_breaks)
  }
  if (!is.null(ylims)) {
    p <- p + ggplot2::coord_cartesian(ylim = ylims)
  }
  p
}
