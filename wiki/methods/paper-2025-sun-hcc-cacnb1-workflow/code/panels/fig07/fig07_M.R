# src/panels/fig07/fig07_M.R — CIBERSORT 22 immune cell stacked barplots (locked equal-width frames <=1%, orig 7M order/palette)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

suppressPackageStartupMessages(library(grid))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07_cibersort22_scores.tsv"), check.names = FALSE)
ct_ord <- names(PAL_CIBERSORT22)
df$cell_type <- factor(df$cell_type, levels = ct_ord)

# Deterministic within-group patient ordering: center-peaked Mast_cells_resting + Macrophages_M2
# (disclosed explicitly in runs/fig07_notes.md)
ord_pat <- function(grp_nm) {
  sub <- df[df$mbds_group == grp_nm, , drop = FALSE]
  key <- aggregate(proportion ~ patient_id,
                   sub[sub$cell_type %in% c("Mast_cells_resting", "Macrophages_M2"), ], sum)
  key <- key[order(key$proportion, key$patient_id), ]
  n <- nrow(key)
  left_idx  <- seq(1, n, by = 2)
  right_idx <- rev(seq(2, n, by = 2))
  key$patient_id[c(left_idx, right_idx)]
}

make_stack <- function(grp_nm, show_y = TRUE) {
  p_ord <- ord_pat(grp_nm)
  sub <- df[df$mbds_group == grp_nm, , drop = FALSE]
  sub$patient_id <- factor(sub$patient_id, levels = p_ord)
  p <- ggplot(sub, aes(x = patient_id, y = proportion, fill = cell_type)) +
    geom_col(position = position_fill(reverse = TRUE), width = 1.0, colour = NA, show.legend = FALSE) +
    scale_fill_manual(values = PAL_CIBERSORT22, guide = "none") +
    scale_x_discrete(expand = c(0, 0)) +
    scale_y_continuous(breaks = seq(0, 1, 0.2), labels = fmt_num_axis(1), expand = c(0, 0)) +
    labs(x = NULL, y = if (show_y) "Proportion" else NULL) +
    theme_sun_box() +
    theme(
      panel.border = element_rect(colour = INK_BLACK, fill = NA, linewidth = 0.65),
      axis.text.x  = element_blank(),
      axis.ticks.x = element_blank(),
      axis.title.y = element_text(size = 7.4, colour = INK_BLACK, margin = margin(r = 1)),
      axis.text.y  = if (show_y) element_text(size = 6.4, colour = INK_BLACK) else element_blank(),
      axis.ticks.y = if (show_y) element_line(colour = INK_BLACK, linewidth = 0.45) else element_blank(),
      plot.margin  = margin(2, 2, 2, 2)
    )
  gt <- ggplot2::ggplotGrob(p)
  p_idx <- which(gt$layout$name == "panel")[1]
  # Lock IDENTICAL exact vector plot box (74.0 x 72.0 pt) for MBDS-low and MBDS-high (0.00% drift)
  gt$widths[gt$layout$l[p_idx]]  <- grid::unit(74.0, "pt")
  gt$heights[gt$layout$t[p_idx]] <- grid::unit(72.0, "pt")
  gt
}

gt_lo <- make_stack("MBDS-low",  show_y = TRUE)
gt_hi <- make_stack("MBDS-high", show_y = FALSE)

disp_22 <- unname(DISP_CIBERSORT22[ct_ord])

draw_fn <- function() {
  # Exact pt coordinates on 2.76 x 2.74 in (198.72 x 197.28 pt) canvas
  # Place left panel with y-axis + 74pt plot box, right panel with exact 74pt plot box aligned horizontally
  y_box_center <- unit(148.0, "pt")
  # Compute exact x-center of the 74pt plot boxes by anchoring left edges
  lo_left_w <- sum(gt_lo$widths[seq_len(gt_lo$layout$l[which(gt_lo$layout$name == "panel")[1]] - 1L)])
  hi_left_w <- sum(gt_hi$widths[seq_len(gt_hi$layout$l[which(gt_hi$layout$name == "panel")[1]] - 1L)])
  lo_tot_w  <- sum(gt_lo$widths)
  hi_tot_w  <- sum(gt_hi$widths)

  x_lo_box0 <- unit(41.0, "pt")
  x_hi_box0 <- unit(119.5, "pt")

  pushViewport(viewport(x = x_lo_box0 - lo_left_w + 0.5 * lo_tot_w, y = y_box_center,
                        width = lo_tot_w, height = sum(gt_lo$heights)))
  grid.draw(gt_lo)
  popViewport()

  pushViewport(viewport(x = x_hi_box0 - hi_left_w + 0.5 * hi_tot_w, y = y_box_center,
                        width = hi_tot_w, height = sum(gt_hi$heights)))
  grid.draw(gt_hi)
  popViewport()

  # Colored cohort banners matching exact 74.0 pt width of the two locked plot boxes
  y_ban <- unit(103.5, "pt")
  grid.rect(x = x_lo_box0 + unit(37.0, "pt"), y = y_ban, width = unit(74.0, "pt"), height = unit(10.5, "pt"),
            gp = gpar(fill = "#9CE0FA", col = INK_BLACK, lwd = 0.65))
  grid.text("MBDS-low", x = x_lo_box0 + unit(37.0, "pt"), y = y_ban,
            gp = gpar(fontsize = 6.5, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY))

  grid.rect(x = x_hi_box0 + unit(37.0, "pt"), y = y_ban, width = unit(74.0, "pt"), height = unit(10.5, "pt"),
            gp = gpar(fill = "#F9B886", col = INK_BLACK, lwd = 0.65))
  grid.text("MBDS-high", x = x_hi_box0 + unit(37.0, "pt"), y = y_ban,
            gp = gpar(fontsize = 6.5, fontface = "bold", col = INK_BLACK, fontfamily = FONT_FAMILY))

  # Bottom 2-column x 11-row compact 22-cell legend matching original Fig 7M order & palette 1:1
  ys <- seq(90.0, 6.0, length.out = 11)
  for (i in 1:11) {
    grid.rect(x = unit(6.0, "pt"), y = unit(ys[i], "pt"), width = unit(5.5, "pt"), height = unit(5.5, "pt"),
              gp = gpar(fill = PAL_CIBERSORT22[ct_ord[i]], col = NA))
    grid.text(disp_22[i], x = unit(11.0, "pt"), y = unit(ys[i], "pt"), just = c("left", "center"),
              gp = gpar(fontsize = 4.6, col = INK_BLACK, fontfamily = FONT_FAMILY))
    j <- i + 11L
    grid.rect(x = unit(103.0, "pt"), y = unit(ys[i], "pt"), width = unit(5.5, "pt"), height = unit(5.5, "pt"),
              gp = gpar(fill = PAL_CIBERSORT22[ct_ord[j]], col = NA))
    grid.text(disp_22[j], x = unit(108.0, "pt"), y = unit(ys[i], "pt"), just = c("left", "center"),
              gp = gpar(fontsize = 4.6, col = INK_BLACK, fontfamily = FONT_FAMILY))
  }
}

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_M.pdf"), 2.76, 2.74, draw_fn = draw_fn)
