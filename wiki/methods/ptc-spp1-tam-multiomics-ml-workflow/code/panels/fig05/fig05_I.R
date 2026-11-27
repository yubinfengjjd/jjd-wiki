#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 5 Panel I (Iron Law 7 R2 · 14.2pt Optical Parity +-10%)
# 60-mo Overall Survival Univariate Logistic GLM OR Forest Plot (61/39 tight layout)
# GLM/Firth sensitivity disclosures in runs/fig05_notes.md (zero grey footer!)
# Physical Size : 7.20 x 4.20 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(patchwork)
  library(grid)
})

or_df <- data.table::fread(file.path(DATA_DIR, "fig05", "fig05_logistic_or_forest.tsv"), data.table = FALSE)
d <- or_df %>% dplyr::filter(outcome == "OS_at_60mo")
stopifnot(nrow(d) == 11L, all(is.finite(d$OR)), all(is.finite(d$CI_low)), all(is.finite(d$CI_high)))

cov_ord <- c(
  "SPP1_TAM_high_exploratory",
  "SPP1_TAM_high_outcome_blind_median",
  "Diagnosis_age",
  "Sex_male",
  "pT2",
  "pT34",
  "pN1",
  "pM1",
  "pStage_II",
  "pStage_III_IV",
  "BRAF_mut"
)

cov_expr_map <- function(cv, is_bold) {
  w <- function(inner) if (is_bold) sprintf("bold(%s)", inner) else inner
  if (cv == "SPP1_TAM_high_exploratory") {
    return(if (is_bold) 'paste(bolditalic("SPP1"^"+"*"TAM"), bold(" (maxstat)"))' else 'paste(italic("SPP1"^"+"*"TAM"), " (maxstat)")')
  }
  if (cv == "SPP1_TAM_high_outcome_blind_median") {
    return(if (is_bold) 'paste(bolditalic("SPP1"^"+"*"TAM"), bold(" (median)"))' else 'paste(italic("SPP1"^"+"*"TAM"), " (median)")')
  }
  if (cv == "Diagnosis_age") return(w('"Diagnosis age"'))
  if (cv == "Sex_male")      return(w('"Sex (male)"'))
  if (cv == "pT2")           return(w('"pT2"'))
  if (cv == "pT34")          return(w('"pT3/4"'))
  if (cv == "pN1")           return(w('"pN1"'))
  if (cv == "pM1")           return(w('"pM1"'))
  if (cv == "pStage_II")     return(w('"pStage II"'))
  if (cv == "pStage_III_IV") return(w('"pStage III/IV"'))
  if (cv == "BRAF_mut")      return(if (is_bold) 'paste(bolditalic("BRAF"), bold(" mutation"))' else 'paste(italic("BRAF"), " mutation")')
  sprintf('"%s"', cv)
}

en_dash <- intToUtf8(0x2013L)
d <- d %>%
  dplyr::mutate(
    cov_f     = factor(covariate, levels = rev(cov_ord)),
    y_num     = as.numeric(cov_f),
    sig       = p_value < 0.05,
    p_txt     = vapply(p_value, w3_fmt_p_short, character(1)),
    or_txt    = sprintf("%.2f(%.2f%s%.2f)", OR, CI_low, en_dash, CI_high),
    ci_hi_cap = pmin(CI_high, 25),
    or_cap    = pmin(OR, 25),
    trunc_hi  = CI_high > 25,
    face_txt  = ifelse(sig, "bold", "plain"),
    lbl_expr  = mapply(cov_expr_map, covariate, sig, USE.NAMES = FALSE)
  ) %>%
  dplyr::arrange(y_num)

n_rows <- nrow(d)
y_lims <- c(0.35, n_rows + 1.50)

# Scaled optical typography (14.2 pt body, 15.2 pt bold headers -> ~27-28 px ink height at full-page scale!)
pt_body <- 14.2
pt_or   <- 13.8
pt_hdr  <- 15.0

p_tbl <- ggplot2::ggplot(d, ggplot2::aes(y = y_num)) +
  ggplot2::geom_text(ggplot2::aes(x = 0.00, label = lbl_expr), parse = TRUE, hjust = 0,
                     size = f5_pt2mm(pt_body), colour = "#111111") +
  ggplot2::geom_text(ggplot2::aes(x = 2.08, label = p_txt, fontface = face_txt), hjust = 0.5,
                     size = f5_pt2mm(pt_body), colour = "#111111") +
  ggplot2::geom_text(ggplot2::aes(x = 3.06, label = or_txt, fontface = face_txt), hjust = 0.5,
                     size = f5_pt2mm(pt_or), colour = "#111111") +
  ggplot2::annotate("text", x = 2.08, y = n_rows + 1.00, label = 'bold(italic("P") * " value")',
                    parse = TRUE, size = f5_pt2mm(pt_hdr), hjust = 0.5, colour = "#111111") +
  ggplot2::annotate("text", x = 3.06, y = n_rows + 1.00, label = "OR (95% CI)",
                    fontface = "bold", size = f5_pt2mm(pt_hdr), hjust = 0.5, colour = "#111111") +
  ggplot2::annotate("segment", x = 0.0, xend = 3.78, y = n_rows + 0.50, yend = n_rows + 0.50,
                    linewidth = 1.05, colour = "#111111") +
  ggplot2::scale_x_continuous(limits = c(0, 3.80), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = y_lims, expand = c(0, 0)) +
  ggplot2::theme_void(base_size = pt_body, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin     = ggplot2::margin(14, 0, 24, 10)
  )

p_for <- ggplot2::ggplot(d, ggplot2::aes(y = y_num)) +
  ggplot2::annotate("segment", x = 1, xend = 1, y = 0.35, yend = n_rows + 0.50,
                    linetype = "dashed", colour = "#444444", linewidth = 0.90) +
  ggplot2::geom_segment(
    data = dplyr::filter(d, !trunc_hi),
    ggplot2::aes(x = CI_low, xend = ci_hi_cap, y = y_num, yend = y_num),
    linewidth = 1.10, colour = "#111111"
  ) +
  ggplot2::geom_segment(
    data = dplyr::filter(d, trunc_hi),
    ggplot2::aes(x = CI_low, xend = 25.8, y = y_num, yend = y_num),
    linewidth = 1.15, colour = "#111111",
    arrow = grid::arrow(length = grid::unit(0.24, "cm"), type = "closed")
  ) +
  ggplot2::geom_point(ggplot2::aes(x = or_cap, y = y_num, colour = sig), size = 4.1) +
  ggplot2::annotate("text", x = 13.0, y = n_rows + 1.00, label = "Odds Ratio (60-mo OS)",
                    fontface = "bold", size = f5_pt2mm(pt_hdr), hjust = 0.5, colour = "#111111") +
  ggplot2::annotate("segment", x = 0, xend = 26.2, y = n_rows + 0.50, yend = n_rows + 0.50,
                    linewidth = 1.05, colour = "#111111") +
  ggplot2::scale_colour_manual(values = c("TRUE" = "#BC3C29", "FALSE" = "#0072B5")) +
  ggplot2::scale_x_continuous(limits = c(-0.4, 26.8), breaks = c(0, 5, 15, 25), expand = c(0.01, 0)) +
  ggplot2::scale_y_continuous(limits = y_lims, expand = c(0, 0)) +
  ggplot2::labs(x = NULL, y = NULL) +
  f5_theme(framed = FALSE) +
  ggplot2::theme(
    legend.position = "none",
    axis.line.y     = ggplot2::element_blank(),
    axis.ticks.y    = ggplot2::element_blank(),
    axis.text.y     = ggplot2::element_blank(),
    axis.line.x     = ggplot2::element_line(colour = "#111111", linewidth = F5_LWD_AXIS),
    axis.ticks.x    = ggplot2::element_line(colour = "#111111", linewidth = F5_LWD_TICK),
    axis.text.x     = ggplot2::element_text(size = 13.0, colour = "#111111", margin = ggplot2::margin(t = 3)),
    plot.margin     = ggplot2::margin(14, 10, 4, 2)
  )

p_I <- (p_tbl | p_for) + patchwork::plot_layout(widths = c(1.68, 1.00))
export_panel_ggplot(p_I, "fig05", "I", width_in = 7.20, height_in = 4.20, dpi = 300L)
rm(list = ls()); gc()
