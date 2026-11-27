#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 5 Panel F (Iron Law 7 R2 · 0 Scatter-Text Intersection)
# Meta-PTC Cohort Co-abundance Spearman Correlation (All N=331; excl. pNX in fig05_notes.md)
# Physical Size : 3.20 x 3.85 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig05", "fig05_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(scales)
  library(grid)
})

meta_df  <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_meta_ptc_abundance.tsv"), data.table = FALSE)
stats_df <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_group_stats_fdr.tsv"), data.table = FALSE)
sp_f_all <- stats_df %>% dplyr::filter(family == "fig05F_spearman_meta_ptc_all")
stopifnot(nrow(meta_df) == 331L, nrow(sp_f_all) == 1L)

meta_df$tg_f <- factor(
  meta_df$tissue_group,
  levels = c("Normal", "pN0", "pN1", "pNX_or_NA"),
  labels = c("Normal", "pN0", "pN1", "pNX/NA")
)

xr <- range(meta_df$TM4SF1_Malig, na.rm = TRUE)
yr <- range(meta_df$SPP1_TAM, na.rm = TRUE)
xs <- diff(xr); ys <- diff(yr)

# Generous upper-left sky headroom so 4-line compact Spearman callout has 0/331 scatter intersections!
x_lim <- c(xr[1] - 0.05 * xs, xr[2] + 0.04 * xs)
y_lim <- c(yr[1] - 0.04 * ys, yr[2] + 0.22 * ys)
x_txt <- x_lim[1] + 0.025 * diff(x_lim)
y_top <- y_lim[2] - 0.025 * diff(y_lim)
dy    <- 0.088 * diff(y_lim)

p_F <- ggplot2::ggplot(meta_df, ggplot2::aes(x = TM4SF1_Malig, y = SPP1_TAM)) +
  ggplot2::geom_point(ggplot2::aes(colour = tg_f), size = 1.60, alpha = 0.76) +
  ggplot2::geom_smooth(method = "lm", se = TRUE, colour = "#111111", fill = "#C8C8C8", linewidth = 1.35) +
  ggplot2::scale_colour_manual(
    values = c("Normal" = "#7093B6", "pN0" = "#A8CF87", "pN1" = "#D67A6E", "pNX/NA" = "#B0B0B0"),
    name = NULL
  ) +
  ggplot2::scale_x_continuous(limits = x_lim, expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = y_lim, expand = c(0, 0)) +
  ggplot2::annotate("text", x = x_txt, y = y_top, hjust = 0, vjust = 1,
                    size = f5_pt2mm(11.6), colour = "#111111", label = "Spearman's") +
  ggplot2::annotate("text", x = x_txt, y = y_top - dy, hjust = 0, vjust = 1,
                    size = f5_pt2mm(11.6), colour = "#111111", parse = TRUE,
                    label = sprintf('italic("R") * " = %.2f"', sp_f_all$spearman_rho[1])) +
  ggplot2::annotate("text", x = x_txt, y = y_top - 2 * dy, hjust = 0, vjust = 1,
                    size = f5_pt2mm(11.6), colour = "#111111", parse = TRUE,
                    label = 'italic("P") * " < 2.2e-16"') +
  ggplot2::annotate("text", x = x_txt, y = y_top - 3 * dy, hjust = 0, vjust = 1,
                    size = f5_pt2mm(11.6), colour = "#111111", parse = TRUE,
                    label = sprintf('italic("N") * " = %d"', as.integer(sp_f_all$n_a[1]))) +
  ggplot2::labs(title = "Meta-PTC Cohort", x = w3_ylab_tm4sf1(), y = w3_ylab_spp1()) +
  f5_theme(framed = TRUE) +
  ggplot2::theme(
    axis.title        = ggplot2::element_text(size = 13.0, colour = "#111111"),
    legend.position   = c(0.79, 0.21),
    legend.key.size   = grid::unit(11, "pt"),
    legend.text       = ggplot2::element_text(size = 10.2, colour = "#111111"),
    legend.background = ggplot2::element_rect(fill = scales::alpha("white", 0.92), colour = "#222222", linewidth = 0.55),
    legend.margin     = ggplot2::margin(3, 6, 3, 5),
    plot.margin       = ggplot2::margin(14, 6, 6, 6)
  ) +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 2.6, alpha = 1)))

export_panel_ggplot(p_F, "fig05", "F", width_in = 3.20, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
