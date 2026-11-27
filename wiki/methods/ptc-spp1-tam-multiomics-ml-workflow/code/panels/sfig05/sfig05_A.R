#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 5 Panel A (Iron Law 7 Pure Canvas · Seurat Stacked Violin Style)
# Activation of CancerSEA_Metastasis across 5 Scoring Algorithms (n = 1,936 cells)
# Exact 1:1 ORIG topology: ZERO vertical panel gap, solid black frames, pure filled violins,
# vector HTML/plotmath superscripts (ZERO tofu!), interior y-ticks, zero grey banners/notes!
# Physical Size : 7.50 x 5.60 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(ggtext)
})

m5_df <- data.table::fread(file.path(DATA_DIR, "fig02", "sfig05_metastasis_5methods.tsv"), data.table = FALSE)
stopifnot(
  nrow(m5_df) == 9680L,
  all(is.finite(m5_df$score)),
  length(unique(m5_df$method)) == 5L,
  length(unique(m5_df$epi_subtype)) == 5L
)

SUB_RAW  <- c("APOE+ Malig", "C3+ Malig", "FN1+ Malig", "IGSF1+ Malig", "TM4SF1+ Malig")
SUB_KEY  <- c("APOE+Malig", "C3+Malig", "FN1+Malig", "IGSF1+Malig", "TM4SF1+Malig")
METH_ORD <- c("AUCell", "UCell", "singscore", "ssGSEA", "AddModuleScore")

PAL_S5 <- stats::setNames(
  c("#4B52E8", "#CF3937", "#75995C", "#ECE68D", "#446880"),
  SUB_KEY
)

m5_df <- m5_df %>%
  dplyr::mutate(
    sub_clean = factor(SUB_KEY[match(epi_subtype, SUB_RAW)], levels = SUB_KEY),
    method    = factor(method, levels = METH_ORD)
  )
stopifnot(!any(is.na(m5_df$sub_clean)), !any(is.na(m5_df$method)))

# Vector HTML <sup>+</sup> on x-axis & vector plotmath superscripts on legend (ZERO tofu!)
x_lbl_md <- stats::setNames(
  c(
    "<b>APOE<sup>+</sup>Malig</b>",
    "<b>C3<sup>+</sup>Malig</b>",
    "<b>FN1<sup>+</sup>Malig</b>",
    "<b>IGSF1<sup>+</sup>Malig</b>",
    "<b style='color:#C63B2B'>TM4SF1<sup>+</sup>Malig</b>"
  ),
  SUB_KEY
)

leg_expr <- expression(
  "APOE"^"+" * "Malig",
  "C3"^"+" * "Malig",
  "FN1"^"+" * "Malig",
  "IGSF1"^"+" * "Malig",
  "TM4SF1"^"+" * "Malig"
)

# Clean interior y-breaks strictly inside [min+15%, max-15%] so adjacent facet ticks never touch seam!
interior_breaks <- function(lims) {
  span <- diff(lims)
  cand <- scales::pretty_breaks(n = 3)(lims)
  cand <- cand[cand > lims[1] + 0.14 * span & cand < lims[2] - 0.14 * span]
  if (length(cand) == 0L) round(mean(lims), 2) else cand
}
fmt_minus <- function(x) gsub("-", "\u2212", format(x, trim = TRUE, scientific = FALSE))

p_S5 <- ggplot2::ggplot(m5_df, ggplot2::aes(x = sub_clean, y = score, fill = sub_clean)) +
  ggplot2::geom_violin(trim = TRUE, scale = "width", width = 0.84, colour = "#222222", linewidth = 0.55) +
  ggplot2::facet_grid(method ~ ., scales = "free_y") +
  ggplot2::scale_fill_manual(values = PAL_S5, labels = leg_expr, name = "Cluster") +
  ggplot2::scale_x_discrete(labels = x_lbl_md) +
  ggplot2::scale_y_continuous(breaks = interior_breaks, labels = fmt_minus,
                              expand = ggplot2::expansion(mult = c(0.08, 0.08))) +
  ggplot2::labs(title = "CancerSEA_Metastasis", x = NULL, y = "Expression Level") +
  theme_npj_panel(base_size = 12.0, framed = TRUE) +
  ggplot2::theme(
    panel.border       = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 0.90),
    axis.line          = ggplot2::element_blank(),
    axis.ticks         = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks.length  = grid::unit(3.8, "pt"),
    panel.spacing      = grid::unit(0, "pt"),
    plot.title         = ggplot2::element_text(size = 16.5, face = "bold", colour = "#111111",
                                               hjust = 0.5, margin = ggplot2::margin(b = 8)),
    strip.background   = ggplot2::element_blank(),
    strip.text.y.right = ggplot2::element_text(angle = 0, hjust = 0, face = "bold", size = 17.6,
                                               colour = "#111111", margin = ggplot2::margin(l = 6, r = 4)),
    axis.text.x        = ggtext::element_markdown(angle = 42, hjust = 1, vjust = 1, size = 12.2),
    axis.text.y        = ggplot2::element_text(size = 9.8, colour = "#111111"),
    axis.title.y       = ggplot2::element_text(size = 13.8, face = "bold", colour = "#111111",
                                               margin = ggplot2::margin(r = 8)),
    legend.position    = "right",
    legend.key.size    = grid::unit(15.0, "pt"),
    legend.key         = ggplot2::element_rect(colour = "#111111", linewidth = 0.55),
    legend.title       = ggplot2::element_text(size = 13.2, face = "bold", colour = "#111111"),
    legend.text        = ggplot2::element_text(size = 11.8, face = "plain", colour = "#111111"),
    legend.margin      = ggplot2::margin(0, 2, 0, 10),
    plot.margin        = ggplot2::margin(10, 4, 8, 8)
  )

export_panel_ggplot(p_S5, "sfig05", "A", width_in = 7.50, height_in = 5.60, dpi = 300L)
rm(list = ls()); gc()
