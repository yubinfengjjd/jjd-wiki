#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel F (Atomic Panel Script)
# Native Libra DEG Volcano (delta_pct vs avg_logFC) with High-Contrast Black Callouts
# Physical Size : 4.75 x 4.65 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(ggrepel)
  library(grid)
})

deg <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_libra_ln_deg.tsv"), data.table = FALSE)
stopifnot(nrow(deg) > 1000, all(is.finite(deg$delta_pct)), all(is.finite(deg$avg_logFC)))

# Winsorize display y-range transparently (distinct triangle markers + explicit uncapped range note)
win_cap <- 3.6
n_win   <- sum(abs(deg$avg_logFC) > win_cap, na.rm = TRUE)
fc_min  <- min(deg$avg_logFC, na.rm = TRUE)
fc_max  <- max(deg$avg_logFC, na.rm = TRUE)

deg <- deg %>%
  dplyr::mutate(
    fc_plot = pmin(pmax(avg_logFC, -win_cap), win_cap),
    pt_type = factor(ifelse(abs(avg_logFC) > win_cap, "winsor", "inrange"), levels = c("inrange", "winsor")),
    status  = dplyr::case_when(
      p_val_adj_BH < 0.05 & avg_logFC >= 0.5  & delta_pct >= 0.08  ~ "up",
      p_val_adj_BH < 0.05 & avg_logFC <= -0.5 & delta_pct <= -0.08 ~ "down",
      TRUE ~ "ns"
    )
  )

n_up <- sum(deg$status == "up")
n_dn <- sum(deg$status == "down")
st_lvls <- c("down", "ns", "up")
deg$status <- factor(deg$status, levels = st_lvls)
deg <- deg[order(deg$status == "ns", decreasing = TRUE), ]

# Prioritize key canonical myeloid markers from paper + top Libra hits
key_up <- c("SPP1", "CCL18", "MARCO", "GPNMB", "S100A9", "CYP27A1", "MGST1", "FBP1", "CPM", "APOC1")
key_dn <- c("HLA-DRB5", "HLA-B", "HSPA1A", "MS4A6A", "FCGR3A", "FGL2", "EPSTI1", "SERPING1", "IFI27")

lab_up <- deg %>%
  dplyr::filter(status == "up") %>%
  dplyr::mutate(is_key = gene %in% key_up) %>%
  dplyr::arrange(dplyr::desc(is_key), dplyr::desc(delta_pct * abs(avg_logFC))) %>%
  head(10)
lab_dn <- deg %>%
  dplyr::filter(status == "down") %>%
  dplyr::mutate(is_key = gene %in% key_dn) %>%
  dplyr::arrange(dplyr::desc(is_key), dplyr::desc(abs(delta_pct) * abs(avg_logFC))) %>%
  head(9)
lab_df <- dplyr::bind_rows(lab_up, lab_dn)

leg_lbls <- c(
  "down" = sprintf("down (%d)", n_dn),
  "ns"   = "ns",
  "up"   = sprintf("up (%d)", n_up)
)

p_F <- ggplot2::ggplot(deg, ggplot2::aes(x = delta_pct, y = fc_plot, color = status)) +
  ggplot2::geom_hline(yintercept = c(-0.5, 0.5), linetype = "dashed", colour = "#888888", linewidth = 0.45) +
  ggplot2::geom_vline(xintercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.45) +
  ggplot2::geom_point(ggplot2::aes(size = status, shape = pt_type), alpha = 0.85, stroke = 0) +
  ggrepel::geom_label_repel(
    data = lab_df, ggplot2::aes(x = delta_pct, y = fc_plot, label = gene),
    inherit.aes = FALSE,
    fill = "white", colour = TOKEN_INK_PRIMARY,
    size = 2.35, fontface = "bold.italic",
    label.size = 0.35, label.padding = grid::unit(0.13, "lines"), label.r = grid::unit(0.12, "lines"),
    box.padding = 0.22, point.padding = 0.14,
    segment.size = 0.35, segment.colour = "#333333",
    max.overlaps = 40, seed = 42
  ) +
  ggplot2::scale_color_manual(
    values = c("down" = "#2B5B8F", "ns" = "#C9CFD6", "up" = "#C8372D"),
    labels = leg_lbls, name = "Change"
  ) +
  ggplot2::scale_shape_manual(
    values = c("inrange" = 16, "winsor" = 17),
    labels = c("inrange" = "in-range", "winsor" = paste0("winsorized (", intToUtf8(0x00B1L), "3.6)")),
    name = NULL
  ) +
  ggplot2::scale_size_manual(values = c("down" = 1.45, "ns" = 0.70, "up" = 1.45), guide = "none") +
  ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0.06, 0.12))) +
  ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0.06, 0.06))) +
  ggplot2::labs(
    title = paste0("Myeloid cells (LN+ vs. LN", intToUtf8(0x2212L), ")"),
    x = paste0(intToUtf8(0x0394L), " Percentage difference"),
    y = "Log-Fold change"
  ) +
  ggplot2::guides(
    color = ggplot2::guide_legend(order = 1, override.aes = list(size = 2.4, alpha = 1)),
    shape = ggplot2::guide_legend(order = 2, override.aes = list(size = 2.0, colour = "#333333", alpha = 1))
  ) +
  theme_npj_panel(base_size = 8.4, framed = TRUE) +
  ggplot2::theme(
    panel.border      = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.85),
    plot.title        = ggplot2::element_text(size = 8.8, face = "bold"),
    legend.position   = c(0.81, 0.21),
    legend.background = ggplot2::element_rect(fill = "white", colour = TOKEN_BORDER_BLACK, linewidth = 0.45),
    legend.title      = ggplot2::element_text(size = 6.8, face = "bold"),
    legend.text       = ggplot2::element_text(size = 6.3),
    legend.key.height = grid::unit(8, "pt"),
    legend.spacing.y  = grid::unit(1, "pt"),
    legend.margin     = ggplot2::margin(2, 4, 2, 4),
    plot.margin       = ggplot2::margin(10, 6, 6, 4)
  )

export_panel_ggplot(p_F, "fig03", "F", width_in = 4.75, height_in = 4.65, dpi = 300L)
rm(list = ls()); gc()
