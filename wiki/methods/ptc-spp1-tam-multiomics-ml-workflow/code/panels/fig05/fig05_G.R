#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 5 Panel G (Iron Law 7 Pure Canvas · Native survminer L2)
# Native Package: survminer::ggsurvplot on real survival::survfit objects (OS)
# Cutpoint/sensitivity disclosures in runs/fig05_notes.md (zero grey canvas text)
# Physical Size : 4.90 x 3.85 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(survival)
  library(survminer)
  library(ggplot2)
  library(cowplot)
  library(grid)
})

surv_df <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_survival_data.tsv"), data.table = FALSE)
km_df   <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_km_stats_sensitivity.tsv"), data.table = FALSE)
stopifnot(nrow(surv_df) > 400, nrow(km_df) >= 12)

make_km_facet <- function(pn_val, show_y = TRUE) {
  dp <- surv_df %>%
    dplyr::filter(!is.na(OS_months), !is.na(OS), harmonized_pN == pn_val) %>%
    dplyr::mutate(group_f = factor(group_exploratory, levels = c("High", "Low")))

  fit <- survival::survfit(survival::Surv(OS_months, OS) ~ group_f, data = dp)
  km_max <- km_df %>% dplyr::filter(endpoint == "OS", pn_stratum == pn_val,
                                    cutoff_mode == "exploratory_same_cohort_maxstat")
  stopifnot(nrow(km_max) == 1L)

  g_obj <- survminer::ggsurvplot(
    fit           = fit,
    data          = dp,
    palette       = unname(W3_PAL_F5_KM_OS[c("High", "Low")]),
    size          = 1.35,
    censor        = TRUE,
    censor.shape  = "+",
    censor.size   = 4.2,
    conf.int      = FALSE,
    pval          = FALSE,
    legend        = "none",
    xlim          = c(0, 160),
    break.time.by = 48,
    ylim          = c(0.48, 1.03),
    xlab          = "Time (months)",
    ylab          = if (show_y) "OS" else "",
    ggtheme       = f5_theme(framed = FALSE)
  )

  lbl_hi <- sprintf('italic("SPP1"^"+"*"TAM")["high"]*" (n=%d)"', as.integer(km_max$n_high[1]))
  lbl_lo <- sprintf('italic("SPP1"^"+"*"TAM")["low"]*" (n=%d)"',  as.integer(km_max$n_low[1]))

  p_km <- g_obj$plot +
    ggplot2::scale_x_continuous(limits = c(0, 160), breaks = c(0, 48, 96, 144), expand = c(0.03, 0)) +
    ggplot2::scale_y_continuous(limits = c(0.48, 1.03), breaks = seq(0.5, 1.0, 0.1), expand = c(0.01, 0)) +
    # Clean pure-black 2.0x optical-scale legend + bold italic P cleanly below KM curves
    ggplot2::annotate("segment", x = 3, xend = 19, y = 0.715, yend = 0.715,
                      colour = W3_PAL_F5_KM_OS[["High"]], linewidth = 1.35) +
    ggplot2::annotate("text", x = 23, y = 0.715, hjust = 0, vjust = 0.5,
                      size = f5_pt2mm(10.5), colour = "#111111", parse = TRUE, label = lbl_hi) +
    ggplot2::annotate("segment", x = 3, xend = 19, y = 0.640, yend = 0.640,
                      colour = W3_PAL_F5_KM_OS[["Low"]], linewidth = 1.35) +
    ggplot2::annotate("text", x = 23, y = 0.640, hjust = 0, vjust = 0.5,
                      size = f5_pt2mm(10.5), colour = "#111111", parse = TRUE, label = lbl_lo) +
    ggplot2::annotate("text", x = 5, y = 0.535, hjust = 0, vjust = 0.5,
                      size = f5_pt2mm(F5_PT_KM_P), colour = "#111111", parse = TRUE,
                      label = w3_fmt_p_expr(km_max$logrank_p[1])) +
    ggplot2::theme(
      axis.line       = ggplot2::element_line(colour = "#111111", linewidth = F5_LWD_AXIS),
      axis.ticks      = ggplot2::element_line(colour = "#111111", linewidth = F5_LWD_TICK),
      axis.text.x     = ggplot2::element_text(size = F5_PT_AXIS_TXT, colour = "#111111"),
      axis.text.y     = if (show_y) ggplot2::element_text(size = F5_PT_AXIS_TXT, colour = "#111111") else ggplot2::element_blank(),
      axis.ticks.y    = if (show_y) ggplot2::element_line(colour = "#111111", linewidth = F5_LWD_TICK) else ggplot2::element_blank(),
      axis.line.y     = if (show_y) ggplot2::element_line(colour = "#111111", linewidth = F5_LWD_AXIS) else ggplot2::element_blank(),
      axis.title.x    = ggplot2::element_text(size = F5_PT_AXIS_TIT, colour = "#111111", margin = ggplot2::margin(t = 4)),
      axis.title.y    = ggplot2::element_text(size = F5_PT_AXIS_TIT, colour = "#111111", margin = ggplot2::margin(r = 4)),
      plot.margin     = ggplot2::margin(3, 6, 4, if (show_y) 8 else 4)
    )

  # Iconic ORIG Fig 5G white-fill black-bordered bold italic pN0 / pN1 top strip box
  p_strip <- ggplot2::ggplot() +
    ggplot2::annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "white", colour = "#111111", linewidth = 1.05) +
    ggplot2::annotate("text", x = 0.5, y = 0.5, label = pn_val, size = f5_pt2mm(F5_PT_TITLE),
                      fontface = "bold.italic", colour = "#111111") +
    ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.margin = ggplot2::margin(10, 6, 2, if (show_y) 55 else 4))

  cowplot::plot_grid(p_strip, p_km, ncol = 1, rel_heights = c(0.145, 0.855))
}

p_G <- cowplot::plot_grid(make_km_facet("pN0", TRUE), make_km_facet("pN1", FALSE),
                          nrow = 1, rel_widths = c(1.18, 1.0)) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

export_panel_ggplot(p_G, "fig05", "G", width_in = 4.90, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
