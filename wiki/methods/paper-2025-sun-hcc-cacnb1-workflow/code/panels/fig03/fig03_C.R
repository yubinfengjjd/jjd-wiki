# src/panels/fig03/fig03_C.R — C9 AUC ranking + left grey density + inset ROC (Apparent vs Nested 5-fold OOF)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

suppressPackageStartupMessages(library(cowplot))

gmm_df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_gmm_65535_models.tsv"), check.names = FALSE)
roc_tr <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_train_best_roc.tsv"), check.names = FALSE)
oof_df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_nested_cv_oof_predictions.tsv"), check.names = FALSE)

c9 <- gmm_df[gmm_df$gmm_cluster == "C9", , drop = FALSE]
c9 <- c9[order(c9$auc_apparent), , drop = FALSE]
c9$rank_c9 <- seq_len(nrow(c9))
n_c9 <- nrow(c9)
max_auc <- max(c9$auc_apparent, na.rm = TRUE)
min_auc <- min(c9$auc_apparent, na.rm = TRUE)

# Thin smooth monotone ranking curve to ~400 points preserving exact endpoints
idx_keep <- unique(c(1L, round(seq(1, n_c9, length.out = 380)), n_c9))
c9_thin <- c9[idx_keep, , drop = FALSE]

# Pure deterministic empirical ROC curve sweep on frozen OOF probabilities (zero hypothesis test)
oof_ord <- oof_df[order(-oof_df$oof_prob), , drop = FALSE]
n_pos <- sum(oof_ord$y_true == 1)
n_neg <- sum(oof_ord$y_true == 0)
oof_roc <- data.frame(
  specificity = c(1, 1 - cumsum(oof_ord$y_true == 0) / n_neg),
  sensitivity = c(0, cumsum(oof_ord$y_true == 1) / n_pos)
)

auc_app <- roc_tr$auc_apparent[1]
ci_app_lo <- roc_tr$ci_low[1]; ci_app_hi <- roc_tr$ci_high[1]
auc_oof <- roc_tr$auc_oof_cv[1]
ci_oof_lo <- roc_tr$oof_ci_low[1]; ci_oof_hi <- roc_tr$oof_ci_high[1]

# Main C9 ranking panel
x_lo <- min_auc - 0.002
x_hi <- max_auc + 0.022
p_main <- ggplot(c9_thin, aes(x = auc_apparent, y = rank_c9)) +
  geom_ribbon(aes(xmin = x_lo, xmax = auc_apparent), fill = "#FCE2BF", alpha = 0.85) +
  geom_line(colour = "#EBA759", linewidth = 1.65) +
  annotate("segment", x = x_lo, xend = max_auc, y = n_c9, yend = n_c9, colour = "#9E5410", linewidth = 1.2) +
  annotate("point", x = max_auc, y = n_c9, colour = "#9E5410", size = 3.0) +
  annotate("text", x = max_auc + 0.003, y = n_c9, label = sprintf("%.3f", max_auc),
           hjust = 0, vjust = 0.5, size = 9.0 / ggplot2::.pt, fontface = "bold", colour = INK_BLACK) +
  annotate("segment", x = max_auc + 0.008, xend = max_auc + 0.008,
           y = n_c9 * 0.94, yend = n_c9 * 0.63,
           linetype = "dotted", colour = INK_BLACK, linewidth = 0.85,
           arrow = arrow(length = unit(5.5, "pt"), type = "closed")) +
  scale_x_continuous(limits = c(x_lo, x_hi), breaks = c(0.88, 0.90), labels = c("0.88", "0.90"), expand = c(0, 0)) +
  scale_y_continuous(limits = c(-n_c9 * 0.05, n_c9 * 1.07), expand = c(0, 0)) +
  labs(title = "AUC ranking in C9", x = "AUC", y = NULL) +
  theme_sun_box() +
  theme(
    axis.text.y  = element_blank(),
    axis.ticks.y = element_blank(),
    plot.title   = element_text(size = 10.8, hjust = 0.5),
    plot.margin  = margin(4, 5, 4, 1)
  )

# Left grey marginal density strip (rotated vertical) with crisp vertical "5590 models" label
dens <- density(c9$rank_c9, from = 1, to = n_c9, n = 200)
d_marg <- data.frame(y = dens$x, x = -dens$y)
max_dx <- max(dens$y)
p_left <- ggplot(d_marg, aes(x = x, y = y)) +
  geom_polygon(fill = "#D0D0D0", colour = NA) +
  annotate("text", x = -max_dx * 0.38, y = n_c9 * 0.34,
           label = sprintf("%d models", n_c9),
           angle = 90, hjust = 0.5, vjust = 0.5, size = 8.4 / ggplot2::.pt, colour = INK_BLACK) +
  scale_x_continuous(limits = c(-max_dx * 1.10, 0), expand = c(0, 0)) +
  scale_y_continuous(limits = c(-n_c9 * 0.05, n_c9 * 1.07), expand = c(0, 0)) +
  theme_void() +
  theme(plot.margin = margin(20, 0, 26, 2))

# Inset ROC showing ONLY true empirical Apparent ROC (solid black) & Nested 5-fold OOF ROC (dashed crimson)
# Zero synthetic CI shading; both real AUCs and 95% CIs reported cleanly
roc_ord <- roc_tr[order(-roc_tr$specificity, roc_tr$sensitivity), , drop = FALSE]
inset_lbl <- sprintf("App: %.3f\n(%.2f-%.2f)\nOOF: %.3f\n(%.2f-%.2f)",
                     auc_app, ci_app_lo, ci_app_hi, auc_oof, ci_oof_lo, ci_oof_hi)
p_inset <- ggplot(roc_ord, aes(x = specificity, y = sensitivity)) +
  annotate("segment", x = 1, y = 0, xend = 0, yend = 1, colour = "#CCCCCC", linewidth = 0.40) +
  geom_path(colour = INK_BLACK, linewidth = 0.85) +
  geom_path(data = oof_roc, aes(x = specificity, y = sensitivity),
            colour = "#C0392B", linetype = "dashed", linewidth = 0.72, inherit.aes = FALSE) +
  annotate("text", x = 0.03, y = 0.03, label = inset_lbl,
           hjust = 1, vjust = 0, size = 6.2 / ggplot2::.pt, colour = INK_BLACK, lineheight = 1.05) +
  scale_x_reverse(limits = c(1.02, -0.02), expand = c(0, 0)) +
  scale_y_continuous(limits = c(-0.02, 1.02), expand = c(0, 0)) +
  labs(x = "Specificity", y = "Sensitivity") +
  theme_sun_box(base_size = 7.0) +
  theme(
    axis.text = element_blank(),
    axis.ticks = element_blank(),
    axis.title = element_text(size = 7.6, colour = INK_BLACK),
    panel.border = element_rect(fill = NA, colour = INK_BLACK, linewidth = 0.70),
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(2, 2, 2, 2)
  )

p_comb <- cowplot::ggdraw() +
  cowplot::draw_plot(p_left,  x = 0.00, y = 0.00, width = 0.21, height = 1.00) +
  cowplot::draw_plot(p_main,  x = 0.19, y = 0.00, width = 0.81, height = 1.00) +
  cowplot::draw_plot(p_inset, x = 0.45, y = 0.14, width = 0.50, height = 0.41)

save_panel_pdf_png(p_comb, file.path(PAPER_ROOT, "runs", "panels", "fig03", "fig03_C.pdf"), 3.08, 3.70)
