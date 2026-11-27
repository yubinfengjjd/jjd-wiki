#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 7 Panel E (Iron Law 7 Pure Canvas · Full-Fill 1.5x Scale)
# Native Package: rmda::plot_decision_curve(standardize = TRUE) +
#                 rmda:::Add_CostBenefit_Axis() with reclaimed vertical margins
#                 Directly backed by 100% frozen Step 09 DCA curves (20/20 verified)
# Physical Size : 3.15 x 3.30 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))

suppressPackageStartupMessages({
  library(rmda)
  library(data.table)
})

t5 <- w3b_load_top5_test()

# Hard-verify 20/20 valid cohort x model DCA curves across the entire frozen TSV (zero swallowed errors)
dca_all_cohorts <- t5$all[t5$all$curve == "DCA" & t5$all$curve_type == "model", , drop = FALSE]
n_valid_curves <- nrow(unique(dca_all_cohorts[, c("cohort", "model")]))
stopifnot(n_valid_curves == 20L, all(is.finite(dca_all_cohorts$x)), all(is.finite(dca_all_cohorts$y)))
cat(sprintf("[VERIFY fig07_E] %d/20 frozen cohort x model DCA curves finite & valid.\n", n_valid_curves))

dca_test <- t5$test[t5$test$curve == "DCA", , drop = FALSE]
models5  <- t5$models
short5   <- w3b_short_model(models5)

# Construct genuine rmda 'decision_curve' objects directly from 100% frozen TSV (0.0 recomputation drift!)
d_all  <- dca_test[dca_test$curve_type == "treat_all"  & dca_test$model == models5[1], ]
d_none <- dca_test[dca_test$curve_type == "treat_none" & dca_test$model == models5[1], ]
d_all  <- d_all[order(d_all$x), ]
d_none <- d_none[order(d_none$x), ]
prev_rho <- d_all$y[which.min(abs(d_all$x - 0.0))]

make_frozen_dc <- function(mod_name, lbl) {
  dm <- dca_test[dca_test$curve_type == "model" & dca_test$model == mod_name, ]
  dm <- dm[order(dm$x), ]
  mk <- function(df_sub, m_lbl) {
    data.frame(
      thresholds = df_sub$x,
      FPF = NA_real_, TPF = NA_real_,
      NB  = df_sub$y,
      sNB = df_sub$y / prev_rho,
      rho = prev_rho,
      TPR = NA_real_, FPR = NA_real_,
      model = m_lbl,
      NB_lower = NA_real_, NB_upper = NA_real_,
      sNB_lower = NA_real_, sNB_upper = NA_real_,
      stringsAsFactors = FALSE
    )
  }
  dd <- rbind(mk(dm, lbl), mk(d_all, "All"), mk(d_none, "None"))
  structure(
    list(derived.data = dd, policy = "opt-in", confidence.intervals = "none"),
    class = "decision_curve"
  )
}

dc_list <- lapply(seq_along(models5), function(i) make_frozen_dc(models5[i], short5[i]))

draw_fig07_E <- function() {
  old_par <- graphics::par(no.readonly = TRUE)
  on.exit(graphics::par(old_par), add = TRUE)

  # Reclaim rmda's hardcoded c(7.6, 4.1, 3.1, 2.1) margin by calling cost.benefit.axis = FALSE
  # and adding rmda:::Add_CostBenefit_Axis() directly at compact line = 2.65 (fills 7E vertically!)
  graphics::par(
    mar      = c(4.75, 3.05, 0.90, 0.45),
    mgp      = c(1.65, 0.38, 0),
    tcl      = -0.26,
    cex.axis = 0.72,
    cex.lab  = 0.88,
    font.lab = 2,
    bg       = "white",
    col.axis = "#111111",
    col.lab  = "#111111"
  )

  rmda::plot_decision_curve(
    dc_list,
    curve.names          = short5,
    cost.benefit.axis    = FALSE,
    standardize          = TRUE,
    confidence.intervals = FALSE,
    col                  = c(unname(t5$pal[models5]), "#888888", "#111111"),
    lty                  = c(1, 1, 1, 1, 1, 2, 1),
    lwd                  = c(1.85, 1.85, 1.85, 1.85, 1.85, 1.35, 1.35),
    xlim                 = c(0, 1),
    ylim                 = c(-0.13, 1.02),
    xlab                 = "",
    ylab                 = "Standardized Net Benefit",
    legend.position      = "none"
  )

  # Compact primary x-axis title + native rmda secondary Cost:Benefit Ratio axis (all 6 ticks visible!)
  graphics::mtext("High Risk Threshold", side = 1, line = 1.45, font = 2, cex = 0.82, col = "#111111")
  op_cb <- graphics::par(cex.axis = 0.62, mgp = c(1.65, 0.36, 0))
  rmda:::Add_CostBenefit_Axis(
    xlim            = c(0, 1),
    cost.benefits   = c("1:100", "1:4", "2:3", "3:2", "4:1", "100:1"),
    n.cost.benefits = 6L,
    line            = 2.60,
    policy          = "opt-in"
  )
  graphics::par(op_cb)
  graphics::mtext("Cost:Benefit Ratio", side = 1, line = 3.85, font = 2, cex = 0.82, col = "#111111")

  # Crisp 7-entry legend strictly inside upper-right open whitespace (x >= 0.52, y >= 0.44: 0 curve hits!)
  graphics::legend(
    "topright",
    legend    = c(short5, "All", "None"),
    col       = c(unname(t5$pal[models5]), "#888888", "#111111"),
    lty       = c(1, 1, 1, 1, 1, 2, 1),
    lwd       = c(1.85, 1.85, 1.85, 1.85, 1.85, 1.35, 1.35),
    bty       = "n",
    cex       = 0.51,
    text.font = 2,
    text.col  = "#111111",
    seg.len   = 1.15,
    x.intersp = 0.45,
    y.intersp = 1.15,
    inset     = c(0.005, 0.005)
  )
}

export_panel_draw(draw_fig07_E, "fig07", "E", width_in = 3.15, height_in = 3.30, dpi = 300L)
rm(list = ls()); gc()
