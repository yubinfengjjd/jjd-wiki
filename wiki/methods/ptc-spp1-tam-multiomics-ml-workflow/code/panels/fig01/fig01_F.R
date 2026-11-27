#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 1 Panel F (Atomic Panel Script)
# Dual Stacked Composition Bars (5 Samples Horizontal + 3 Tissues Vertical)
# Physical Size : 7.90 x 4.80 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig02", "fig02_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
  library(patchwork)
  library(scales)
  library(grid)
})

comp_samp <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_composition_sample.tsv"), data.table = FALSE)
comp_tiss <- data.table::fread(file.path(DATA_DIR, "fig01", "fig01_composition_tissue.tsv"), data.table = FALSE)
stopifnot(nrow(comp_samp) >= 20, nrow(comp_tiss) >= 15)

ct_ord <- c("T cell", "B cell", "Throcytes", "Fib", "NK cell", "Plasma", "Myeloid", "Endo")
samp_ord <- c("Patient 01# ANT", "Patient 03# ANT", "Patient 01# Tumor(LN-)",
              "Patient 03# Tumor(LN-)", "Patient 02# Tumor(LN+)")
tiss_ord <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")

comp_samp$sample_id    <- factor(w2_fmt_tissue(comp_samp$sample_id), levels = w2_fmt_tissue(samp_ord))
# Match ORIG Fig 1F horizontal stacking order: Endo on left (0.00) -> T cell on right (1.00)
comp_samp$celltype     <- factor(comp_samp$celltype, levels = ct_ord)
comp_tiss$tissue_group <- factor(w2_fmt_tissue(comp_tiss$tissue_group), levels = w2_fmt_tissue(tiss_ord))
comp_tiss$celltype     <- factor(comp_tiss$celltype, levels = ct_ord)

p_left <- ggplot2::ggplot(comp_samp, ggplot2::aes(x = proportion, y = sample_id, fill = celltype)) +
  ggplot2::geom_col(width = 0.66, position = "fill", colour = NA) +
  ggplot2::scale_fill_manual(values = W2_PAL_FIG1_CT8, breaks = ct_ord, name = "Celltype") +
  ggplot2::scale_x_continuous(limits = c(0, 1.001), breaks = seq(0, 1, 0.25),
                              labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0, 0)) +
  ggplot2::labs(x = "Percentage", y = NULL) +
  ggplot2::guides(fill = ggplot2::guide_legend(nrow = 1, title.position = "left")) +
  theme_npj_panel(base_size = 8.4, framed = FALSE) +
  ggplot2::theme(
    axis.line       = ggplot2::element_line(colour = TOKEN_BORDER_BLACK, linewidth = 0.70),
    axis.ticks      = ggplot2::element_line(colour = TOKEN_BORDER_BLACK, linewidth = 0.60),
    axis.text.y     = ggplot2::element_text(size = 8.0, colour = TOKEN_INK_PRIMARY),
    axis.text.x     = ggplot2::element_text(size = 7.4, angle = 35, hjust = 1),
    legend.position = "top",
    legend.key.size = grid::unit(9, "pt"),
    legend.text     = ggplot2::element_text(size = 7.4),
    legend.title    = ggplot2::element_text(size = 8.0, face = "bold"),
    plot.margin     = ggplot2::margin(14, 8, 6, 10)
  )

# Compute exact normalized stacking bounds + translucent connecting ribbons across ANT -> Tumor(LN-) -> Tumor(LN+)
bar_w <- 0.62
tiss_lvls <- levels(comp_tiss$tissue_group)
stack_list <- lapply(seq_along(tiss_lvls), function(xi) {
  tg <- tiss_lvls[xi]
  sub <- comp_tiss[comp_tiss$tissue_group == tg, ]
  # Stack from bottom (Endo = last in ct_ord) to top (T cell = first in ct_ord), matching ggplot2 geom_col(levels=ct_ord)
  ord_bot_top <- rev(ct_ord)
  props <- sapply(ord_bot_top, function(ct) {
    v <- sub$proportion[as.character(sub$celltype) == ct]
    if (length(v) == 0) 0 else sum(v, na.rm = TRUE)
  })
  props <- props / sum(props)
  ymax <- cumsum(props)
  ymin <- c(0, head(ymax, -1))
  data.frame(
    x_num    = xi,
    tissue   = tg,
    celltype = factor(ord_bot_top, levels = ct_ord),
    ymin     = ymin,
    ymax     = ymax,
    stringsAsFactors = FALSE
  )
})
stack_df <- do.call(rbind, stack_list)

ribbon_rows <- list()
for (k in seq_len(length(tiss_lvls) - 1)) {
  d1 <- stack_df[stack_df$x_num == k, ]
  d2 <- stack_df[stack_df$x_num == k + 1, ]
  for (ct in ct_ord) {
    r1 <- d1[as.character(d1$celltype) == ct, ]
    r2 <- d2[as.character(d2$celltype) == ct, ]
    ribbon_rows[[length(ribbon_rows) + 1]] <- data.frame(
      poly_id  = paste0("seg", k, "_", ct),
      celltype = factor(ct, levels = ct_ord),
      x        = c(k + bar_w / 2, k + 1 - bar_w / 2, k + 1 - bar_w / 2, k + bar_w / 2),
      y        = c(r1$ymin, r2$ymin, r2$ymax, r1$ymax),
      stringsAsFactors = FALSE
    )
  }
}
ribbon_df <- do.call(rbind, ribbon_rows)

p_right <- ggplot2::ggplot() +
  ggplot2::geom_polygon(
    data = ribbon_df,
    ggplot2::aes(x = x, y = y, group = poly_id, fill = celltype),
    alpha = 0.34, colour = NA, show.legend = FALSE
  ) +
  ggplot2::geom_rect(
    data = stack_df,
    ggplot2::aes(xmin = x_num - bar_w / 2, xmax = x_num + bar_w / 2, ymin = ymin, ymax = ymax, fill = celltype),
    colour = NA, show.legend = FALSE
  ) +
  ggplot2::scale_fill_manual(values = W2_PAL_FIG1_CT8, breaks = ct_ord, guide = "none") +
  ggplot2::scale_x_continuous(breaks = seq_along(tiss_lvls), labels = tiss_lvls, limits = c(0.48, 3.52), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(labels = scales::percent_format(accuracy = 1), limits = c(0, 1.001), expand = c(0, 0)) +
  ggplot2::labs(x = NULL, y = "percentage") +
  theme_npj_panel(base_size = 8.4, framed = FALSE) +
  ggplot2::theme(
    axis.line       = ggplot2::element_line(colour = TOKEN_BORDER_BLACK, linewidth = 0.70),
    axis.ticks      = ggplot2::element_line(colour = TOKEN_BORDER_BLACK, linewidth = 0.60),
    axis.text.x     = ggplot2::element_text(size = 8.0, angle = 40, hjust = 1),
    axis.text.y     = ggplot2::element_text(size = 7.4),
    legend.position = "none",
    plot.margin     = ggplot2::margin(14, 8, 6, 4)
  )

p_F <- (p_left | p_right) +
  patchwork::plot_layout(widths = c(1.52, 1.0), guides = "collect") &
  ggplot2::theme(legend.position = "top", legend.box.margin = ggplot2::margin(l = 16, b = 2))

export_panel_ggplot(p_F, "fig01", "F", width_in = 7.90, height_in = 4.80, dpi = 300L)
rm(list = ls()); gc()
