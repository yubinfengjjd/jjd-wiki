#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 4 Panel B (Iron Law 7 Pure Canvas · 2-Row RCTD Violins)
# Spot-Level RCTD Proportions for SPP1+ TAM & TM4SF1+ Malignant across Clusters 0-15
# Vector plotmath superscripts (ZERO tofu!)
# Physical Size : 5.10 x 5.10 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(tidyr)
  library(ggplot2)
  library(scales)
})

props_df <- data.table::fread(file.path(DATA_DIR, "fig04", "sfig04_rctd_spot_props.tsv"), data.table = FALSE)
stopifnot(nrow(props_df) == 16293L, all(is.finite(props_df$SPP1_TAM_prop)), all(is.finite(props_df$TM4SF1_Malig_prop)))

lbl_spp1 <- "bold('SPP1'^'+'*' TAM')"
lbl_tm4  <- "bold('TM4SF1'^'+'*' malignant')"

props_long <- props_df %>%
  dplyr::select(cluster, !!lbl_spp1 := SPP1_TAM_prop, !!lbl_tm4 := TM4SF1_Malig_prop) %>%
  tidyr::pivot_longer(-cluster, names_to = "pop", values_to = "prop") %>%
  dplyr::mutate(
    cl_f = factor(as.character(cluster), levels = as.character(0:15)),
    pop  = factor(pop, levels = c(lbl_spp1, lbl_tm4))
  )

pal_cl16 <- c(
  "0" = "#E5B93C", "1" = "#D66A34", "2" = "#91323A", "3" = "#69B7CE",
  "4" = "#4A6D8C", "5" = "#00A0B0", "6" = "#87A9C2", "7" = "#7A989A",
  "8" = "#B1DB87", "9" = "#409079", "10" = "#C8E5ED", "11" = "#E6C89E",
  "12" = "#EB6841", "13" = "#CA8298", "14" = "#5E4FA2", "15" = "#DBCFBC"
)

p_B <- ggplot2::ggplot(props_long, ggplot2::aes(x = cl_f, y = prop, fill = cl_f)) +
  ggplot2::geom_violin(scale = "width", trim = TRUE, colour = "#333333", linewidth = 0.35, width = 0.86) +
  ggplot2::stat_summary(fun = stats::median, geom = "point", size = 1.25, colour = "#111111") +
  ggplot2::facet_wrap(~pop, ncol = 1, scales = "free_y", labeller = ggplot2::label_parsed) +
  ggplot2::scale_fill_manual(values = pal_cl16) +
  ggplot2::scale_y_continuous(labels = scales::percent_format(accuracy = 1),
                              expand = ggplot2::expansion(mult = c(0.02, 0.06))) +
  ggplot2::labs(x = "Spatial cluster", y = "RCTD-inferred spot proportion") +
  theme_npj_panel(base_size = 10.6, framed = FALSE) +
  ggplot2::theme(
    legend.position   = "none",
    axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
    axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.72),
    axis.ticks.length = grid::unit(3.2, "pt"),
    strip.background  = ggplot2::element_blank(),
    strip.text        = ggplot2::element_text(size = 11.8, face = "bold", colour = "#111111",
                                              margin = ggplot2::margin(t = 2, b = 4)),
    axis.title.x      = ggplot2::element_text(size = 11.2, colour = "#111111", margin = ggplot2::margin(t = 5)),
    axis.title.y      = ggplot2::element_text(size = 11.2, colour = "#111111", margin = ggplot2::margin(r = 5)),
    axis.text.x       = ggplot2::element_text(size = 8.6, colour = "#111111"),
    axis.text.y       = ggplot2::element_text(size = 9.2, colour = "#111111"),
    panel.spacing     = grid::unit(10, "pt"),
    plot.margin       = ggplot2::margin(14, 10, 8, 8)
  )

export_panel_ggplot(p_B, "sfig04", "B", width_in = 5.10, height_in = 5.10, dpi = 300L)
rm(list = ls()); gc()
