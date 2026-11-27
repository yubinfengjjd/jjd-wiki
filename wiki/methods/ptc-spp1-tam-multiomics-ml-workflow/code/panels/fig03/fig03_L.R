#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel L (Atomic Panel Script · Iron Law 6 1:1 Topology)
# Native Package: gghalves::geom_half_violin (L2) — Seamless Split Half-Violin
#                 + Paired Black Dot-Whisker Pointranges (NO White Boxplot!)
# Physical Size : 2.85 x 3.05 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(tidyr)
  library(ggplot2)
  library(gghalves)
  library(grid)
})

pol_df <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_macro_m1_m2_hypoxia.tsv"), data.table = FALSE)
pol_ln <- pol_df %>%
  dplyr::filter(tissue_group %in% c("Tumor(LN-)", "Tumor(LN+)")) %>%
  dplyr::select(tissue_group, hypoxia = Hypoxia_UCell, `M1 Sig.` = M1_UCell, `M2 Sig.` = M2_UCell) %>%
  tidyr::pivot_longer(-tissue_group, names_to = "sig", values_to = "val") %>%
  dplyr::mutate(
    tissue_group = factor(tissue_group, levels = c("Tumor(LN-)", "Tumor(LN+)")),
    sig          = factor(sig, levels = c("hypoxia", "M1 Sig.", "M2 Sig.")),
    x_num        = as.numeric(sig)
  )

ln_neg <- dplyr::filter(pol_ln, tissue_group == "Tumor(LN-)")
ln_pos <- dplyr::filter(pol_ln, tissue_group == "Tumor(LN+)")

stat_ln <- pol_ln %>%
  dplyr::group_by(sig, x_num, tissue_group) %>%
  dplyr::summarise(
    mn  = mean(val, na.rm = TRUE),
    sd  = stats::sd(val, na.rm = TRUE),
    med = stats::median(val, na.rm = TRUE),
    lo  = pmax(0, mn - sd),
    hi  = mn + sd,
    .groups = "drop"
  ) %>%
  dplyr::mutate(x_off = ifelse(tissue_group == "Tumor(LN-)", x_num - 0.055, x_num + 0.055))

ln_delta <- stat_ln %>%
  dplyr::select(sig, x_num, tissue_group, med) %>%
  tidyr::pivot_wider(names_from = tissue_group, values_from = med) %>%
  dplyr::mutate(lbl = paste0(intToUtf8(0x0394L), sprintf("=%.2f", `Tumor(LN+)` - `Tumor(LN-)`)))

ymax <- max(pol_ln$val, na.rm = TRUE)
minus_ch <- intToUtf8(0x2212L)
leg_expr <- parse(text = c(
  paste0('"Tumor(LN"^"', minus_ch, '"*")"'),
  '"Tumor(LN"^"+"*")"'
))

# Eyedropper-locked ORIG Fig 3L palette: royal blue LN- (#2E6095) + light grass green LN+ (#99CE78)
p_L <- ggplot2::ggplot() +
  gghalves::geom_half_violin(
    data = ln_neg, ggplot2::aes(x = x_num, y = val, fill = tissue_group, group = sig),
    side = "l", nudge = 0, colour = NA, trim = TRUE, scale = "width", width = 0.78
  ) +
  gghalves::geom_half_violin(
    data = ln_pos, ggplot2::aes(x = x_num, y = val, fill = tissue_group, group = sig),
    side = "r", nudge = 0, colour = NA, trim = TRUE, scale = "width", width = 0.78
  ) +
  ggplot2::geom_linerange(
    data = stat_ln, ggplot2::aes(x = x_off, ymin = lo, ymax = hi),
    colour = "#111111", linewidth = 0.78
  ) +
  ggplot2::geom_point(
    data = stat_ln, ggplot2::aes(x = x_off, y = mn),
    colour = "#111111", size = 2.15, shape = 16
  ) +
  ggplot2::geom_text(
    data = ln_delta, ggplot2::aes(x = x_num, y = ymax * 1.07, label = lbl),
    size = 2.15, colour = TOKEN_INK_PRIMARY
  ) +
  ggplot2::scale_fill_manual(
    values = c("Tumor(LN-)" = "#2E6095", "Tumor(LN+)" = "#99CE78"),
    labels = leg_expr, name = NULL
  ) +
  ggplot2::scale_x_continuous(breaks = 1:3, labels = c("hypoxia", "M1 Sig.", "M2 Sig."), limits = c(0.45, 3.55)) +
  ggplot2::scale_y_continuous(limits = c(0, ymax * 1.18), expand = c(0.01, 0)) +
  ggplot2::guides(fill = ggplot2::guide_legend(override.aes = list(colour = NA))) +
  ggplot2::labs(
    x = NULL, y = "UCell score"
  ) +
  theme_npj_panel(base_size = 8.0, framed = TRUE) +
  ggplot2::theme(
    panel.border      = ggplot2::element_rect(fill = NA, colour = "#222222", linewidth = 0.65),
    axis.text.x       = ggplot2::element_text(angle = 38, hjust = 1, size = 7.8),
    legend.position   = "top",
    legend.key.size   = grid::unit(9, "pt"),
    legend.text       = ggplot2::element_text(size = 7.2),
    legend.margin     = ggplot2::margin(0, 0, -2, 0),
    plot.margin       = ggplot2::margin(6, 5, 4, 4)
  )

export_panel_ggplot(p_L, "fig03", "L", width_in = 2.85, height_in = 3.05, dpi = 300L)
rm(list = ls()); gc()
