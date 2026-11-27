#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 5 Panel C (Iron Law 7 R2 · 0 Scatter-Text Intersection)
# TCGA-THCA + GTEx Co-abundance Spearman Correlation (TM4SF1+Malig vs SPP1+TAM)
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

tcga_df  <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_tcga_gtex_abundance.tsv"), data.table = FALSE)
stats_df <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_group_stats_fdr.tsv"), data.table = FALSE)
sp_c     <- stats_df %>% dplyr::filter(family == "fig05C_spearman_tcga_gtex")
stopifnot(nrow(tcga_df) == 1167L, nrow(sp_c) == 1L)

lvl4 <- c("Normal_GTEx", "ANT_TCGA", "pN0", "pN1")
lbl4 <- c("GTEx", "ANT", "pN0", "pN1")
tcga_df <- tcga_df %>%
  dplyr::mutate(
    group4 = dplyr::case_when(
      normal_source == "Normal_GTEx" ~ "Normal_GTEx",
      normal_source == "ANT_TCGA"    ~ "ANT_TCGA",
      tissue_group  == "pN0"         ~ "pN0",
      tissue_group  == "pN1"         ~ "pN1",
      TRUE ~ tissue_group
    ),
    group4_f = factor(group4, levels = lvl4, labels = lbl4)
  )

xr <- range(tcga_df$TM4SF1_Malig, na.rm = TRUE)
yr <- range(tcga_df$SPP1_TAM, na.rm = TRUE)
xs <- diff(xr); ys <- diff(yr)

# Generous upper-left sky headroom so 4-line compact Spearman callout has 0/1167 scatter intersections!
x_lim <- c(xr[1] - 0.05 * xs, xr[2] + 0.03 * xs)
y_lim <- c(yr[1] - 0.04 * ys, yr[2] + 0.22 * ys)
x_txt <- x_lim[1] + 0.025 * diff(x_lim)
y_top <- y_lim[2] - 0.025 * diff(y_lim)
dy    <- 0.088 * diff(y_lim)

p_C <- ggplot2::ggplot(tcga_df, ggplot2::aes(x = TM4SF1_Malig, y = SPP1_TAM)) +
  ggplot2::geom_point(ggplot2::aes(colour = group4_f, shape = group4_f), size = 1.50, alpha = 0.72) +
  ggplot2::geom_smooth(method = "lm", se = TRUE, colour = "#111111", fill = "#C8C8C8", linewidth = 1.35) +
  ggplot2::scale_colour_manual(values = stats::setNames(unname(W3_PAL_F5_TCGA4[lvl4]), lbl4), name = NULL) +
  ggplot2::scale_shape_manual(values = c(16, 17, 16, 16), name = NULL) +
  ggplot2::scale_x_continuous(limits = x_lim, expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = y_lim, expand = c(0, 0)) +
  ggplot2::annotate("text", x = x_txt, y = y_top, hjust = 0, vjust = 1,
                    size = f5_pt2mm(11.6), colour = "#111111", label = "Spearman's") +
  ggplot2::annotate("text", x = x_txt, y = y_top - dy, hjust = 0, vjust = 1,
                    size = f5_pt2mm(11.6), colour = "#111111", parse = TRUE,
                    label = sprintf('italic("R") * " = %.2f"', sp_c$spearman_rho[1])) +
  ggplot2::annotate("text", x = x_txt, y = y_top - 2 * dy, hjust = 0, vjust = 1,
                    size = f5_pt2mm(11.6), colour = "#111111", parse = TRUE,
                    label = 'italic("P") * " < 2.2e-16"') +
  ggplot2::annotate("text", x = x_txt, y = y_top - 3 * dy, hjust = 0, vjust = 1,
                    size = f5_pt2mm(11.6), colour = "#111111", parse = TRUE,
                    label = sprintf('italic("N") * " = %d"', as.integer(sp_c$n_a[1]))) +
  ggplot2::labs(title = "TCGA-THCA + GTEx", x = w3_ylab_tm4sf1(), y = w3_ylab_spp1()) +
  f5_theme(framed = TRUE) +
  ggplot2::theme(
    axis.title        = ggplot2::element_text(size = 13.0, colour = "#111111"),
    legend.position   = c(0.81, 0.21),
    legend.key.size   = grid::unit(11, "pt"),
    legend.text       = ggplot2::element_text(size = 10.2, colour = "#111111"),
    legend.background = ggplot2::element_rect(fill = scales::alpha("white", 0.92), colour = "#222222", linewidth = 0.55),
    legend.margin     = ggplot2::margin(3, 6, 3, 5),
    plot.margin       = ggplot2::margin(14, 6, 6, 6)
  ) +
  ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(size = 2.6, alpha = 1)))

export_panel_ggplot(p_C, "fig05", "C", width_in = 3.20, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
