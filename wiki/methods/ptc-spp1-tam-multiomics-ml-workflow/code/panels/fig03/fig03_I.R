#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel I (Atomic Panel Script)
# Dual-Facet M1 vs M2 Polarization LOESS Scatter (Tissue & Subtype)
# Physical Size : 5.65 x 3.05 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(ggplot2)
  library(patchwork)
  library(grid)
})

pol_df <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_macro_m1_m2_hypoxia.tsv"), data.table = FALSE)
stopifnot(nrow(pol_df) > 100, all(is.finite(pol_df$M1_UCell)), all(is.finite(pol_df$M2_UCell)))

mac_ord <- c("APOC1+ TAM", "C1Q+ TAM", "Cycling Mye", "SPP1+ TAM")
pol_df$tissue_group <- factor(pol_df$tissue_group, levels = c("ANT", "Tumor(LN-)", "Tumor(LN+)"))
pol_df$mye_subtype  <- factor(pol_df$mye_subtype,  levels = mac_ord)

sp_tiss <- pol_df %>%
  dplyr::group_by(tissue_group) %>%
  dplyr::summarise(r = stats::cor(M1_UCell, M2_UCell, method = "spearman"), .groups = "drop")
sp_lbl <- paste(
  sprintf("%s: R = %.2f", gsub("LN-", paste0("LN", intToUtf8(0x2212L)), as.character(sp_tiss$tissue_group)), sp_tiss$r),
  collapse = "\n"
)

pal_tiss_i <- c("ANT" = "#4C86B8", "Tumor(LN-)" = "#388E72", "Tumor(LN+)" = "#C94638")
tiss_disp <- c("ANT", paste0("Tumor(LN", intToUtf8(0x2212L), ")"), "Tumor(LN+)")
sub_expr  <- make_subtype_expr(mac_ord, bold_target = "SPP1+ TAM")

p_I1 <- ggplot2::ggplot(pol_df, ggplot2::aes(x = M1_UCell, y = M2_UCell, color = tissue_group)) +
  ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "#444444", linewidth = 0.45) +
  ggplot2::geom_point(size = 0.72, alpha = 0.65, shape = 16, stroke = 0) +
  ggplot2::geom_smooth(method = "loess", se = FALSE, linewidth = 0.90) +
  ggplot2::scale_color_manual(values = pal_tiss_i, labels = tiss_disp, name = NULL) +
  ggplot2::annotate("text", x = Inf, y = -Inf, label = sp_lbl, hjust = 1.04, vjust = -0.14,
                    size = 2.0, colour = TOKEN_INK_PRIMARY, lineheight = 1.02) +
  ggplot2::labs(x = "M1 Polarization (UCell)", y = "M2 Polarization (UCell)") +
  theme_npj_panel(base_size = 7.8, framed = TRUE) +
  ggplot2::theme(
    panel.border      = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.75),
    legend.position   = "top",
    legend.text       = ggplot2::element_text(size = 6.6),
    legend.key.width  = grid::unit(10, "pt"),
    legend.margin     = ggplot2::margin(0, 0, -2, 0),
    plot.margin       = ggplot2::margin(6, 3, 4, 6)
  )

p_I2 <- ggplot2::ggplot(pol_df, ggplot2::aes(x = M1_UCell, y = M2_UCell, color = mye_subtype)) +
  ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "#444444", linewidth = 0.45) +
  ggplot2::geom_point(size = 0.72, alpha = 0.65, shape = 16, stroke = 0) +
  ggplot2::geom_smooth(method = "loess", se = FALSE, linewidth = 0.90) +
  ggplot2::scale_color_manual(values = TOKEN_PAL_MACRO4, labels = sub_expr, name = NULL) +
  ggplot2::labs(x = "M1 Polarization (UCell)", y = NULL) +
  theme_npj_panel(base_size = 7.8, framed = TRUE) +
  ggplot2::theme(
    panel.border      = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.75),
    axis.text.y       = ggplot2::element_blank(), axis.ticks.y = ggplot2::element_blank(),
    legend.position   = "top",
    legend.text       = ggplot2::element_text(size = 6.2),
    legend.key.width  = grid::unit(9, "pt"),
    legend.margin     = ggplot2::margin(0, 0, -2, 0),
    plot.margin       = ggplot2::margin(6, 4, 4, 2)
  )

p_I <- (p_I1 | p_I2)
export_panel_ggplot(p_I, "fig03", "I", width_in = 5.65, height_in = 3.05, dpi = 300L)
rm(list = ls()); gc()
