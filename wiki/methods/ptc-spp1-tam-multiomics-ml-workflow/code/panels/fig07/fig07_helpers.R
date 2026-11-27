# ==============================================================================
# Iron Law 7 Optical-Scale Helpers for Fig. 7 (Panels A-P) — pmc13788201
# Canvas = 14.40 x 20.05 in (2.0x standard 7.2 in journal width) -> 1.5-2.0x scale
# Pure #111111 publication typography; ZERO grey/red QA subtitles or footers!
# Keeps theme_tokens.R 100% locked; zero hardcoded local paths.
# ==============================================================================

W3B_PAL_TOP5 <- c("#4B89B9", "#D9822B", "#419D78", "#C94A4A", "#8C6BB1")
W3B_PAL_PN   <- c("pN0" = "#4A81B0", "pN1" = "#D86843")
W3B_PAL_CM4  <- c(TN = "#4D82B0", FN = "#3B93A3", FP = "#C69E7C", TP = "#D9914A")
W3B_PAL_COH4 <- c(
  "Train"   = "#2E5B88",
  "Test"    = "#479DB0",
  "Meta(B)" = "#52A66E",
  "Meta(F)" = "#A7D88A"
)

f7_pt2mm <- function(pt) pt / ggplot2::.pt

f7_theme <- function(framed = FALSE) {
  th <- ggplot2::theme_classic(base_size = 10.2, base_family = TOKEN_FONT_FAMILY) +
    ggplot2::theme(
      plot.background   = ggplot2::element_rect(fill = "white", colour = NA),
      panel.background  = ggplot2::element_rect(fill = "white", colour = NA),
      axis.line         = ggplot2::element_line(colour = "#111111", linewidth = 0.95),
      axis.ticks        = ggplot2::element_line(colour = "#111111", linewidth = 0.80),
      axis.ticks.length = grid::unit(3.8, "pt"),
      axis.text         = ggplot2::element_text(colour = "#111111", size = 10.0),
      axis.title        = ggplot2::element_text(colour = "#111111", size = 11.6, face = "bold"),
      plot.title        = ggplot2::element_text(colour = "#111111", size = 13.0, face = "bold", hjust = 0.5, margin = ggplot2::margin(b = 4)),
      legend.background = ggplot2::element_blank(),
      legend.key        = ggplot2::element_blank()
    )
  if (framed) {
    th <- th + ggplot2::theme(
      axis.line    = ggplot2::element_blank(),
      panel.border = ggplot2::element_rect(fill = NA, colour = "#111111", linewidth = 1.00)
    )
  }
  th
}

w3b_short_model <- function(s) {
  s <- gsub("Stepglm\\[backward\\]", "Step[bwd]", s)
  s <- gsub("Stepglm\\[both\\]", "Step[both]", s)
  s
}

w3b_fmt_pval_expr <- function(p) {
  if (!is.finite(p)) return('italic("P") * " = NA"')
  if (p < 2.2e-16) return('italic("P") * " < 2.2e-16"')
  if (p < 1e-3) return(sprintf('italic("P") * " = %.2e"', p))
  sprintf('italic("P") * " = %.3f"', p)
}

w3b_load_top5_test <- function() {
  t5 <- data.table::fread(file.path(DATA_DIR, "fig07", "fig07_top5_roc_pr_dca_cal_thresh.tsv"), data.table = FALSE)
  t5_test <- t5[t5$cohort == "TCGA_test", , drop = FALSE]
  models <- unique(t5_test$model)
  stopifnot(length(models) == 5L)
  pal <- stats::setNames(W3B_PAL_TOP5[seq_along(models)], models)
  list(all = t5, test = t5_test, models = models, pal = pal)
}

w3b_load_ridge_cohort <- function(cohort_key) {
  cm_df    <- data.table::fread(file.path(DATA_DIR, "fig07", "fig07_best_model_preds_cm.tsv"), data.table = FALSE)
  froz_sum <- data.table::fread(file.path(DATA_DIR, "fig07", "step09_frozen_generalization_summary.tsv"), data.table = FALSE)
  d <- cm_df[cm_df$model == "Ridge" & cm_df$cohort == cohort_key, , drop = FALSE]
  stopifnot(nrow(d) > 0, all(is.finite(d$prob)), all(d$truth %in% c(0L, 1L)))
  d$pn_lbl <- factor(ifelse(d$truth == 1L, "pN1", "pN0"), levels = c("pN0", "pN1"))
  fs <- froz_sum[froz_sum$model == "Ridge" & froz_sum$cohort == cohort_key, , drop = FALSE]
  list(d = d, fs = fs)
}

# Iron Law 7 Builder for Panels H, K, N (Pure canvas, ZERO grey subtitle, crisp black top P-bracket!)
w3b_build_ridge_boxplot <- function(cohort_key, title_txt, seed = 42L) {
  obj <- w3b_load_ridge_cohort(cohort_key)
  d   <- obj$d
  thr <- d$frozen_youden_threshold[1]
  wp  <- stats::wilcox.test(prob ~ pn_lbl, data = d)$p.value
  yr  <- range(c(d$prob, thr), na.rm = TRUE)
  y_span <- max(0.22, diff(yr))
  y_br   <- yr[2] + 0.08 * y_span
  y_top  <- yr[2] + 0.24 * y_span
  y_bot  <- max(0.00, yr[1] - 0.05 * y_span)
  pt_sz  <- if (nrow(d) < 60L) 1.85 else if (nrow(d) < 180L) 1.65 else 1.45

  set.seed(seed)
  ggplot2::ggplot(d, ggplot2::aes(x = pn_lbl, y = prob, color = pn_lbl)) +
    ggplot2::geom_hline(yintercept = thr, linetype = "dashed", colour = "#333333", linewidth = 0.65) +
    ggplot2::geom_boxplot(width = 0.48, outlier.shape = NA, fill = NA, linewidth = 0.95) +
    ggplot2::geom_jitter(width = 0.17, height = 0, size = pt_sz, alpha = 0.76, shape = 16, stroke = 0) +
    # Crisp black top P-bracket matching ORIG Fig 7 H/K/N
    ggplot2::annotate("segment", x = 1, xend = 2, y = y_br, yend = y_br, colour = "#111111", linewidth = 0.85) +
    ggplot2::annotate("segment", x = 1, xend = 1, y = y_br - 0.025 * y_span, yend = y_br, colour = "#111111", linewidth = 0.85) +
    ggplot2::annotate("segment", x = 2, xend = 2, y = y_br - 0.025 * y_span, yend = y_br, colour = "#111111", linewidth = 0.85) +
    ggplot2::annotate("text", x = 1.5, y = y_br + 0.03 * y_span, label = w3b_fmt_pval_expr(wp),
                      parse = TRUE, size = f7_pt2mm(10.5), vjust = 0, colour = "#111111") +
    ggplot2::scale_color_manual(values = W3B_PAL_PN) +
    ggplot2::scale_x_discrete(labels = c(parse(text = 'italic("pN0")'), parse(text = 'italic("pN1")'))) +
    ggplot2::scale_y_continuous(limits = c(y_bot, y_top), expand = c(0.01, 0)) +
    ggplot2::labs(title = title_txt, x = NULL, y = "Probability") +
    f7_theme(framed = FALSE) +
    ggplot2::theme(
      legend.position = "none",
      axis.text.x     = ggplot2::element_text(angle = 38, hjust = 1, vjust = 1, size = 11.0, colour = "#111111"),
      axis.text.y     = ggplot2::element_text(size = 10.0, colour = "#111111"),
      axis.title.y    = ggplot2::element_text(size = 11.8, face = "bold", margin = ggplot2::margin(r = 3)),
      plot.margin     = ggplot2::margin(14, 6, 4, 8)
    )
}

# Iron Law 7 Builder for Panels I, L, O (Native pROC direction='<' + 95% CI ribbon + 1.5x typography)
w3b_build_ridge_roc <- function(cohort_key, title_txt, seed = 42L) {
  obj <- w3b_load_ridge_cohort(cohort_key)
  d   <- obj$d
  fs  <- obj$fs

  roc_obj <- pROC::roc(response = d$truth, predictor = d$prob,
                       levels = c(0, 1), direction = "<", quiet = TRUE)
  auc_calc <- as.numeric(pROC::auc(roc_obj))
  stopifnot(abs(auc_calc - d$auc_cohort[1]) < 1e-10)
  if (nrow(fs) > 0) {
    stopifnot(abs(auc_calc - fs$AUROC[1]) < 1e-10)
  }

  set.seed(seed)
  ci_se <- pROC::ci.se(roc_obj, specificities = seq(0, 1, length.out = 101),
                       boot.n = 1000, progress = "none")
  ci_df <- data.frame(
    fpr = 1 - as.numeric(rownames(ci_se)),
    lo  = ci_se[, 1],
    med = ci_se[, 2],
    hi  = ci_se[, 3]
  )
  ci_df <- ci_df[order(ci_df$fpr), , drop = FALSE]

  roc_df <- data.frame(
    fpr = 1 - roc_obj$specificities,
    tpr = roc_obj$sensitivities
  )
  roc_df <- roc_df[order(roc_df$fpr, roc_df$tpr), , drop = FALSE]

  if (nrow(fs) > 0) {
    auc_lbl <- sprintf("AUC = %.3f\n(95%% CI %.3f\u2013%.3f)", fs$AUROC[1], fs$AUROC_lo[1], fs$AUROC_hi[1])
  } else {
    ci_auc <- as.numeric(pROC::ci.auc(roc_obj, method = "delong"))
    auc_lbl <- sprintf("AUC = %.3f\n(95%% CI %.3f\u2013%.3f)", d$auc_cohort[1], ci_auc[1], ci_auc[3])
  }

  ggplot2::ggplot() +
    ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.65) +
    ggplot2::geom_ribbon(data = ci_df, ggplot2::aes(x = fpr, ymin = lo, ymax = hi),
                         fill = "#3D939B", alpha = 0.22) +
    ggplot2::geom_step(data = roc_df, ggplot2::aes(x = fpr, y = tpr),
                       colour = "#246B73", linewidth = 1.20) +
    ggplot2::annotate("text", x = 0.96, y = 0.06, label = auc_lbl,
                      hjust = 1, vjust = 0, size = f7_pt2mm(9.8), fontface = "bold",
                      colour = "#1F6269", lineheight = 1.08) +
    ggplot2::scale_x_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25),
                                labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
    ggplot2::scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25),
                                labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0.02)) +
    ggplot2::coord_equal() +
    ggplot2::labs(title = title_txt, x = "1 - Specificity", y = "Sensitivity") +
    f7_theme(framed = TRUE) +
    ggplot2::theme(
      panel.grid.major = ggplot2::element_line(colour = "#E6E6E6", linewidth = 0.45),
      axis.text        = ggplot2::element_text(size = 9.6, colour = "#111111"),
      axis.title       = ggplot2::element_text(size = 11.4, face = "bold", colour = "#111111"),
      plot.margin      = ggplot2::margin(14, 6, 4, 6)
    )
}

# Iron Law 7 Builder for Panels J, M, P (Ultra-thick white-gap 2x2 CM + enlarged 7-metric card, ZERO red footer!)
w3b_build_ridge_cm <- function(cohort_key, is_meta_frozen = FALSE) {
  obj <- w3b_load_ridge_cohort(cohort_key)
  d   <- obj$d
  fs  <- obj$fs

  tn <- as.integer(d$cm_tn[1]); fp <- as.integer(d$cm_fp[1])
  fn <- as.integer(d$cm_fn[1]); tp <- as.integer(d$cm_tp[1])
  stopifnot(tn + fp + fn + tp == nrow(d))
  if (nrow(fs) > 0) {
    stopifnot(abs(d$Sens[1] - fs$Sens[1]) < 1e-10,
              abs(d$Spec[1] - fs$Spec[1]) < 1e-10,
              abs(d$F1[1]   - fs$F1[1])   < 1e-10,
              abs(d$Acc[1]  - fs$Acc[1])  < 1e-10,
              abs(d$Kappa[1]- fs$Kappa[1])< 1e-10)
  }

  cm_tiles <- data.frame(
    Actual    = factor(c("pN0", "pN1", "pN0", "pN1"), levels = c("pN0", "pN1")),
    Predicted = factor(c("Low", "Low", "High", "High"), levels = c("High", "Low")),
    cnt       = c(tn, fn, fp, tp),
    fill_col  = unname(W3B_PAL_CM4[c("TN", "FN", "FP", "TP")])
  )

  p_mat <- ggplot2::ggplot(cm_tiles, ggplot2::aes(x = Actual, y = Predicted, fill = I(fill_col))) +
    ggplot2::geom_tile(colour = "white", linewidth = 5.0) +
    ggplot2::geom_text(ggplot2::aes(label = cnt), colour = "white", fontface = "bold", size = 6.6) +
    ggplot2::scale_x_discrete(position = "top", expand = c(0, 0)) +
    ggplot2::scale_y_discrete(expand = c(0, 0)) +
    ggplot2::coord_fixed(ratio = 0.76) +
    ggplot2::labs(title = "Actual", x = NULL, y = "Predicted") +
    f7_theme(framed = FALSE) +
    ggplot2::theme(
      axis.line       = ggplot2::element_blank(),
      axis.ticks      = ggplot2::element_blank(),
      plot.title      = ggplot2::element_text(size = 12.6, face = "bold", hjust = 0.5, margin = ggplot2::margin(b = 1)),
      axis.text.x.top = ggplot2::element_text(size = 11.0, face = "bold", colour = "#111111", margin = ggplot2::margin(b = 1)),
      axis.text.y     = ggplot2::element_text(size = 11.0, face = "bold", colour = "#111111", angle = 90, hjust = 0.5, margin = ggplot2::margin(r = 1)),
      axis.title.y    = ggplot2::element_text(size = 12.4, face = "bold", colour = "#111111", margin = ggplot2::margin(r = 2)),
      plot.margin     = ggplot2::margin(12, 8, 2, 8)
    )

  # Crisp enlarged black-bordered 2-row 7-metric summary card matching ORIG Fig 7 J/M/P
  r1_lbl <- c("Sensitivity", "Specificity", "Precision", "Recall")
  r1_val <- sprintf("%.3f", c(d$Sens[1], d$Spec[1], d$Prec[1], d$Rec[1]))
  r1_x   <- c(0.135, 0.385, 0.635, 0.875)

  r2_lbl <- c("F1score", "Accuracy", "Kappa")
  r2_val <- gsub("-", "\u2212", sprintf("%.3f", c(d$F1[1], d$Acc[1], d$Kappa[1])))
  r2_x   <- c(0.22, 0.50, 0.78)

  df_card <- data.frame(
    x   = c(r1_x, r1_x, r2_x, r2_x),
    y   = c(rep(0.81, 4), rep(0.56, 4), rep(0.32, 3), rep(0.09, 3)),
    txt = c(r1_lbl, r1_val, r2_lbl, r2_val),
    ff  = c(rep("bold", 4), rep("plain", 4), rep("bold", 3), rep("plain", 3)),
    stringsAsFactors = FALSE
  )

  p_card <- ggplot2::ggplot() +
    ggplot2::geom_rect(ggplot2::aes(xmin = 0.01, xmax = 0.99, ymin = 0.01, ymax = 0.97),
                       fill = "white", colour = "#111111", linewidth = 1.00) +
    ggplot2::geom_text(data = df_card, ggplot2::aes(x = x, y = y, label = txt, fontface = ff),
                       size = f7_pt2mm(9.0), colour = "#111111") +
    ggplot2::scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
    ggplot2::theme_void() +
    ggplot2::theme(plot.margin = ggplot2::margin(0, 4, 4, 4))

  # Zero red/grey disclaimer footer on canvas (Meta-PTC scale shift disclosed in runs/fig07_notes.md!)
  cowplot::plot_grid(p_mat, p_card, ncol = 1, rel_heights = c(0.64, 0.36))
}
