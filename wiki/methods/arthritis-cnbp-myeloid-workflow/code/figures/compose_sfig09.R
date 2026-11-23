#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 9 (Panels A–C):
# Multivariable Linear Regression Forest Plots (Adjusted for Age + Sex) for CNBP+ Macrophage Signatures
# in GSE225731 (Real, n = 74 RA) + Honest External Cohort Exclusion Cards for E-MTAB-11611 & E-MTAB-6141.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s9_dir <- file.path(base_dir, "runs", "step09_bulk_clinical_glm")

lm_df <- read.csv(file.path(s9_dir, "bulk_GSE225731_multivariable_lm.csv"), stringsAsFactors = FALSE)

# --- Hard Anti-Placeholder Assertion ---
assert_series_distinct(
  list(estimate = lm_df$estimate, conf_low = lm_df$conf.low, conf_high = lm_df$conf.high),
  label = "SFig9A_GSE225731_Forest"
)

# ==============================================================================
# Panel A: GSE225731 Age + Sex Adjusted Multivariable LM Forest Plot
# Exact Author Style (###synovium myeloid.r lines 355-356)
# ==============================================================================
out_order <- c("DAS28CRP", "TJC28", "SJC28", "VASM")
lm_p <- lm_df %>%
  filter(outcome %in% out_order) %>%
  mutate(
    outcome = factor(outcome, levels = out_order),
    sig = fdr < 0.05,
    lbl = sprintf("P = %s, FDR = %s",
                  ifelse(p.value < 0.001, sprintf("%.2e", p.value), sprintf("%.3f", p.value)),
                  ifelse(fdr < 0.001, sprintf("%.2e", fdr), sprintf("%.3f", fdr))),
    lbl_x = ifelse(outcome == "VASM", estimate, conf.high + 2.2),
    lbl_y = ifelse(outcome == "VASM", as.numeric(outcome) + 0.34, as.numeric(outcome)),
    lbl_hjust = ifelse(outcome == "VASM", 0.5, 0)
  )

xmax_a <- max(lm_p$conf.high, na.rm = TRUE) * 1.15

pA <- ggplot(lm_p, aes(x = estimate, y = outcome)) +
  geom_vline(xintercept = 0, linetype = 2, color = "#333333", linewidth = 0.55) +
  geom_errorbarh(aes(xmin = conf.low, xmax = conf.high), height = 0.22, color = "black", linewidth = 0.65) +
  geom_point(aes(shape = sig), size = 2.8, color = "black", fill = "black", show.legend = FALSE) +
  geom_text(aes(x = lbl_x, y = lbl_y, label = lbl, hjust = lbl_hjust),
            size = 2.65, fontface = "bold", color = "black") +
  scale_shape_manual(values = c("TRUE" = 16, "FALSE" = 1)) +
  scale_x_continuous(limits = c(-4, max(xmax_a, 85)), breaks = seq(0, 80, by = 20), expand = c(0.02, 0)) +
  coord_cartesian(ylim = c(0.6, 4.65), clip = "off") +
  labs(
    title = "GSE225731 (adjusted for age + gender)",
    x = "Effect of CNBP+ macrophage signatures (beta, 95% CI)",
    y = NULL
  ) +
  theme_paper4_pub(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 4)),
    axis.text.y = element_text(size = 8.4, face = "bold", color = "black"),
    axis.text.x = element_text(size = 8.0, face = "bold"),
    axis.title.x = element_text(size = 8.2, face = "bold", margin = margin(t = 3)),
    plot.margin = margin(6, 12, 4, 8)
  )

# ==============================================================================
# Panels B & C: Honest Exclusion Cards for ArrayExpress Cohorts (E-MTAB-11611 & E-MTAB-6141)
# ==============================================================================
pB <- make_exclusion_slot(
  header_label = "E-MTAB-11611 (adjusted for age + gender)",
  badge_text = "excluded_external_cohort (ArrayExpress)",
  body_lines = c(
    "CRP & ESR multivariable regression cohort",
    "omitted under P1 local-data boundary.",
    "Not fabricated or substituted from GSE225731."
  ),
  header_fill = "#E4ECF7", header_col = "#1B2A4A", border_col = "#7D95B5", bg_fill = "#FAFBFD"
)

pC <- make_exclusion_slot(
  header_label = "E-MTAB-6141 (adjusted for age + gender)",
  badge_text = "excluded_external_cohort (ArrayExpress)",
  body_lines = c(
    "ESR & Inflammatory score regression cohort",
    "omitted under P1 local-data boundary.",
    "Not fabricated or substituted from GSE225731."
  ),
  header_fill = "#E4ECF7", header_col = "#1B2A4A", border_col = "#7D95B5", bg_fill = "#FAFBFD"
)

# ==============================================================================
# Compose Full Supp Figure 9 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig9.png"))
fig_w <- 16.0
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig9.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.008, y = 0.985) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 12)
}

sfig9_final <- plot_grid(
  tag_panel(pA, "A"),
  tag_panel(pB, "B"),
  tag_panel(pC, "C"),
  nrow = 1, rel_widths = c(0.40, 0.30, 0.30)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig9_final, file.path(base_dir, "review", "sfig09_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
