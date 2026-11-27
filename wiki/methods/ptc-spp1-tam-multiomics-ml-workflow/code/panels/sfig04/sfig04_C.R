#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 4 Panel C (Iron Law 7 Pure Canvas · 4x4 Cluster Pie Grid)
# Clean 'Cluster 0'..'Cluster 15' bold titles (zero n=..., zero red footer note!)
# position_stack(reverse=TRUE) guarantees exact wedge angle alignment for red arrows!
# Vector plotmath superscripts in 2-row legend (ZERO tofu!)
# Physical Size : 11.00 x 7.30 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(tidyr)
  library(ggplot2)
  library(cowplot)
  library(grid)
})

pie_df <- data.table::fread(file.path(DATA_DIR, "fig04", "sfig04_rctd_cluster_pie.tsv"), data.table = FALSE)
stopifnot(nrow(pie_df) == 16L)

CT_MAP <- c(
  "SPP1..TAM"     = "SPP1+TAM",
  "TM4SF1..Malig" = "TM4SF1+Malig",
  "nTFCs"         = "nTFCs",
  "Other_Malig"   = "Other Malig",
  "Other_Myeloid" = "Other Myeloid",
  "T.cell"        = "T cell",
  "NK.cell"       = "NK cell",
  "B.cell"        = "B cell",
  "Plasma"        = "Plasma",
  "Fib"           = "Fib",
  "Endo"          = "Endo"
)

PAL_RCTD11 <- c(
  "Other Malig"   = "#64B5CD",
  "TM4SF1+Malig"  = "#F2CE5A",
  "Fib"           = "#D97A6D",
  "Endo"          = "#F39B7F",
  "nTFCs"         = "#00A087",
  "Other Myeloid" = "#8C6BB1",
  "SPP1+TAM"      = "#E64B35",
  "T cell"        = "#3C5488",
  "B cell"        = "#6F99AD",
  "Plasma"        = "#B4C77C",
  "NK cell"       = "#B7BCD0"
)

LEG_EXPR <- c(
  "'Other Malig'", "'TM4SF1'^'+'*'Malig'", "'Fib'", "'Endo'", "'nTFCs'", "'Other Myeloid'",
  "'SPP1'^'+'*'TAM'", "'T cell'", "'B cell'", "'Plasma'", "'NK cell'"
)

# Real top enriched wedges from sfig04_rctd_cluster_zscore.tsv
ARROW_MAP <- list(
  "10" = "SPP1+TAM",
  "9"  = "TM4SF1+Malig",
  "1"  = "TM4SF1+Malig",
  "13" = "TM4SF1+Malig"
)

pie_long <- pie_df %>%
  tidyr::pivot_longer(-c(cluster, n_spots), names_to = "raw_ct", values_to = "prop") %>%
  dplyr::mutate(
    ct_clean = dplyr::recode(raw_ct, !!!CT_MAP),
    ct_clean = factor(ct_clean, levels = names(PAL_RCTD11))
  )

pie_plots <- lapply(0:15, function(cl) {
  sub <- pie_long %>%
    dplyr::filter(cluster == cl) %>%
    dplyr::arrange(ct_clean) %>%
    dplyr::mutate(
      prop_norm = prop / sum(prop),
      ymax = cumsum(prop_norm),
      ymin = dplyr::lag(ymax, default = 0),
      ymid = (ymin + ymax) / 2
    )

  # position_stack(reverse = TRUE) matches cumsum order 1:1 so red arrow hits exact target wedge!
  p <- ggplot2::ggplot(sub, ggplot2::aes(x = 0.5, y = prop_norm, fill = ct_clean)) +
    ggplot2::geom_col(width = 1.0, position = ggplot2::position_stack(reverse = TRUE),
                      colour = "white", linewidth = 0.25) +
    ggplot2::coord_polar(theta = "y", start = 0, clip = "off") +
    ggplot2::scale_x_continuous(limits = c(0, 1.24)) +
    ggplot2::scale_fill_manual(values = PAL_RCTD11, name = NULL) +
    ggplot2::labs(title = sprintf("Cluster %d", cl)) +
    ggplot2::theme_void(base_size = 10.0, base_family = "sans") +
    ggplot2::theme(
      plot.title      = ggplot2::element_text(size = 11.4, face = "bold", hjust = 0.5, colour = "#111111",
                                              margin = ggplot2::margin(b = 0)),
      legend.position = "none",
      plot.margin     = ggplot2::margin(1, 2, 1, 2)
    )

  cl_key <- as.character(cl)
  if (cl_key %in% names(ARROW_MAP)) {
    tgt <- ARROW_MAP[[cl_key]]
    ym <- sub$ymid[as.character(sub$ct_clean) == tgt]
    if (length(ym) == 1L && is.finite(ym)) {
      p <- p + ggplot2::annotate(
        "segment",
        x = 1.23, xend = 1.01, y = ym, yend = ym,
        colour = "#D62728", linewidth = 1.15,
        arrow = grid::arrow(length = grid::unit(0.15, "cm"), type = "closed")
      )
    }
  }
  p
})

# Crisp 2-row bottom legend with vector plotmath superscripts (ZERO tofu!)
leg_df <- data.frame(
  lbl   = LEG_EXPR,
  col   = unname(PAL_RCTD11),
  row   = c(rep(2, 6), rep(1, 5)),
  col_x = c(0.6, 2.3, 4.1, 5.2, 6.4, 7.6,  1.1, 2.7, 4.1, 5.5, 6.9),
  stringsAsFactors = FALSE
)
p_leg <- ggplot2::ggplot(leg_df, ggplot2::aes(x = col_x, y = row)) +
  ggplot2::geom_tile(ggplot2::aes(fill = I(col)), width = 0.22, height = 0.56, colour = "#333333", linewidth = 0.35) +
  ggplot2::geom_text(ggplot2::aes(x = col_x + 0.17, label = lbl), parse = TRUE, hjust = 0, size = 3.55, colour = "#111111") +
  ggplot2::scale_x_continuous(limits = c(0.2, 9.2), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0.4, 2.6), expand = c(0, 0)) +
  ggplot2::theme_void() +
  ggplot2::theme(plot.margin = ggplot2::margin(2, 10, 4, 10))

p_grid <- cowplot::plot_grid(plotlist = pie_plots, nrow = 4, ncol = 4)
p_C <- cowplot::plot_grid(p_grid, p_leg, ncol = 1, rel_heights = c(0.90, 0.10))

export_panel_ggplot(p_C, "sfig04", "C", width_in = 11.00, height_in = 7.30, dpi = 300L)
rm(list = ls()); gc()
