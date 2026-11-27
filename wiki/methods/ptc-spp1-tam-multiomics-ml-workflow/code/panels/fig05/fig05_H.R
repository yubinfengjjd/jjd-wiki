#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 5 Panel H (Iron Law 7 R2 · Matched 10.4pt pN0/pN1 Legends)
# Native Package: survminer::ggsurvplot on real survival::survfit objects (PFI)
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
    dplyr::filter(!is.na(PFI_months), !is.na(PFI), harmonized_pN == pn_val) %>%
    dplyr::mutate(group_f = factor(group_exploratory, levels = c("High", "Low")))

  fit <- survival::survfit(survival::Surv(PFI_months, PFI) ~ group_f, data = dp)
  km_max <- km_df %>% dplyr::filter(endpoint == "PFI", pn_stratum == pn_val,
                                    cutoff_mode == "exploratory_same_cohort_maxstat")
  stopifnot(nrow(km_max) == 1L)

  # Right-extend pN1 x-limit slightly (keeping exact ticks 0,48,96,144) so full 10.4 pt legend sits cleanly
  # in empty right-bottom quadrant with ZERO KM curve collision and >=10 pt right margin!
  x_max <- if (pn_val == "pN1") 240 else 160

  g_obj <- survminer::ggsurvplot(
    fit           = fit,
    data          = dp,
    palette       = unname(W3_PAL_F5_KM_PFI[c("High", "Low")]),
    size          = 1.35,
    censor        = TRUE,
    censor.shape  = "+",
    censor.size   = 4.2,
    conf.int      = FALSE,
    pval          = FALSE,
    legend        = "none",
    xlim          = c(0, x_max),
    break.time.by = 48,
    ylim          = c(0.48, 1.03),
    xlab          = "Time (months)",
    ylab          = if (show_y) "PFI" else "",
    ggtheme       = f5_theme(framed = FALSE)
  )

  # Identical 10.4 pt legend typography on BOTH pN0 and pN1 (0.0 pt delta <= 0.2 pt)
  x_seg_l <- if (pn_val == "pN1") 52 else 3
  x_seg_r <- if (pn_val == "pN1") 62 else 18
  x_lbl   <- x_seg_r + 3
  leg_pt  <- 10.4
  lbl_hi  <- sprintf('italic("SPP1"^"+"*"TAM")["high"]*" (n=%d)"', as.integer(km_max$n_high[1]))
  lbl_lo  <- sprintf('italic("SPP1"^"+"*"TAM")["low"]*" (n=%d)"',  as.integer(km_max$n_low[1]))

  p_km <- g_obj$plot +
    ggplot2::scale_x_continuous(limits = c(0, x_max), breaks = c(0, 48, 96, 144), expand = c(0.03, 0)) +
    ggplot2::scale_y_continuous(limits = c(0.48, 1.03), breaks = seq(0.5, 1.0, 0.1), expand = c(0.01, 0)) +
    ggplot2::coord_cartesian(xlim = c(0, x_max), ylim = c(0.48, 1.03), clip = "off") +
    ggplot2::annotate("segment", x = x_seg_l, xend = x_seg_r, y = 0.715, yend = 0.715,
                      colour = W3_PAL_F5_KM_PFI[["High"]], linewidth = 1.35) +
    ggplot2::annotate("text", x = x_lbl, y = 0.715, hjust = 0, vjust = 0.5,
                      size = f5_pt2mm(leg_pt), colour = "#111111", parse = TRUE, label = lbl_hi) +
    ggplot2::annotate("segment", x = x_seg_l, xend = x_seg_r, y = 0.640, yend = 0.640,
                      colour = W3_PAL_F5_KM_PFI[["Low"]], linewidth = 1.35) +
    ggplot2::annotate("text", x = x_lbl, y = 0.640, hjust = 0, vjust = 0.5,
                      size = f5_pt2mm(leg_pt), colour = "#111111", parse = TRUE, label = lbl_lo) +
    ggplot2::annotate("text", x = x_seg_l + 2, y = 0.535, hjust = 0, vjust = 0.5,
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
      plot.margin     = ggplot2::margin(3, if (show_y) 4 else 8, 4, if (show_y) 6 else 2)
    )

  p_strip <- ggplot2::ggplot() +
    ggplot2::annotate("rect", xmin = 0, xmax = 1, ymin = 0, ymax = 1, fill = "white", colour = "#111111", linewidth = 1.05) +
    ggplot2::annotate("text", x = 0.5, y = 0.5, label = pn_val, size = f5_pt2mm(F5_PT_TITLE),
                      fontface = "bold.italic", colour = "#111111") +
    ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.margin = ggplot2::margin(10, if (show_y) 4 else 8, 2, if (show_y) 53 else 2))

  cowplot::plot_grid(p_strip, p_km, ncol = 1, rel_heights = c(0.145, 0.855))
}

p_H <- cowplot::plot_grid(make_km_facet("pN0", TRUE), make_km_facet("pN1", FALSE),
                          nrow = 1, rel_widths = c(1.04, 1.00)) +
  ggplot2::theme(plot.background = ggplot2::element_rect(fill = "white", colour = NA))

export_panel_ggplot(p_H, "fig05", "H", width_in = 4.90, height_in = 3.85, dpi = 300L)
rm(list = ls()); gc()
