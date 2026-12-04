#!/usr/bin/env Rscript
# SFig 8B: PKM & LDHA boxplots (top) + Glucose & Pyruvate metabolism vertical rainclouds (bottom)
# Binds frozen data_small/s13_visium_spots_spatial_ssgsea.tsv.gz across public PsA slides GSM7146857 & GSM7146858.
# Strict zero inline stat calls; single shared bottom legend.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(gghalves)
  library(patchwork)
})

root <- resolve_paper_root()
v <- fread(file.path(root, "data_small", "s13_visium_spots_spatial_ssgsea.tsv.gz"))

prep_slide <- function(slide_id) {
  sub <- copy(v[sample == slide_id])
  mye_sum <- sub$c2l_CNBP_pos_Mac + sub$c2l_Other_Myeloid
  mye_nod <- mye_sum > mean(mye_sum)
  m_cnbp  <- mean(sub$c2l_CNBP_pos_Mac[mye_nod])
  sub[, grp := ifelse(mye_nod & c2l_CNBP_pos_Mac > m_cnbp, "CNBP+ macrophage",
               ifelse(mye_nod, "Other myeloid", "Others"))]
  sub[grp %in% c("CNBP+ macrophage", "Other myeloid")][, grp := factor(grp, levels = c("CNBP+ macrophage", "Other myeloid"))]
}

d57 <- prep_slide("GSM7146857")
d58 <- prep_slide("GSM7146858")
pal_2 <- c("CNBP+ macrophage" = "#F4CA64", "Other myeloid" = "#83B4DC")
lbl_2 <- make_sup_expr_vec(c("CNBP+ macrophage", "Other myeloid"), bold_face = TRUE)
names(lbl_2) <- c("CNBP+ macrophage", "Other myeloid")

make_box <- function(dt, col_name, title_txt, ylab_txt = NULL) {
  d <- dt[is.finite(get(col_name)), .(grp, val = get(col_name))]
  ymax <- quantile(d$val, 0.995, na.rm = TRUE)
  ggplot(d, aes(x = grp, y = val, fill = grp)) +
    geom_boxplot(width = 0.54, outlier.shape = NA, colour = "#222222", linewidth = 0.38) +
    scale_fill_manual(values = pal_2, labels = lbl_2, name = NULL) +
    scale_y_continuous(limits = c(0, ymax * 1.08), breaks = pretty_breaks(n = 4)) +
    labs(title = title_txt, x = NULL, y = ylab_txt) +
    theme_jtm_box(base_size = 8.0) +
    theme(
      plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_blank(),
      axis.ticks.x = element_blank(),
      axis.title.y = element_text(size = 8.2, face = "bold"),
      axis.text.y = element_text(size = 7.4, face = "bold"),
      legend.position = "none",
      plot.margin = margin(2, 5, 3, 5)
    )
}

make_rc <- function(dt, col_name, title_txt, ylab_txt = NULL, show_leg = FALSE) {
  d <- dt[is.finite(get(col_name)), .(grp, val = get(col_name))]
  yr <- quantile(d$val, c(0.005, 0.995), na.rm = TRUE)
  yspan <- max(diff(yr), 0.05)
  d[, x_num := as.numeric(grp)]

  ggplot(d, aes(x = x_num, y = val, fill = grp)) +
    gghalves::geom_half_violin(
      aes(group = grp), side = "r", position = position_nudge(x = 0.08),
      colour = "#333333", linewidth = 0.28, alpha = 0.80, trim = TRUE, scale = "width", width = 0.44
    ) +
    geom_boxplot(
      aes(x = x_num - 0.08, group = grp), width = 0.20, outlier.shape = NA,
      colour = "#222222", linewidth = 0.35
    ) +
    scale_fill_manual(values = pal_2, labels = lbl_2, name = NULL) +
    scale_x_continuous(limits = c(0.50, 2.65), breaks = c(1, 2)) +
    scale_y_continuous(limits = c(yr[1] - 0.04 * yspan, yr[2] + 0.08 * yspan), breaks = pretty_breaks(n = 4)) +
    labs(title = title_txt, x = NULL, y = ylab_txt) +
    theme_jtm_box(base_size = 8.0) +
    theme(
      plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 2)),
      axis.text.x = element_blank(),
      axis.ticks.x = element_blank(),
      axis.title.y = element_text(size = 8.2, face = "bold"),
      axis.text.y = element_text(size = 7.4, face = "bold"),
      legend.position = if (show_leg) "bottom" else "none",
      legend.key.size = unit(3.8, "mm"),
      legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.4),
      plot.margin = margin(2, 5, 2, 5)
    )
}

top_row <- (make_box(d57, "expr_PKM", "GSM7146857", "PKM expression") |
            make_box(d58, "expr_PKM", "GSM7146858", NULL) |
            make_box(d57, "expr_LDHA", "GSM7146857", "LDHA expression") |
            make_box(d58, "expr_LDHA", "GSM7146858", NULL)) +
  plot_layout(widths = c(1, 1, 1, 1))

bot_row <- (make_rc(d57, "ssgsea_HALLMARK_GLYCOLYSIS", "GSM7146857", "Glucose metabolism", FALSE) |
            make_rc(d58, "ssgsea_HALLMARK_GLYCOLYSIS", "GSM7146858", NULL, FALSE) |
            make_rc(d57, "ssgsea_REACTOME_PYRUVATE", "GSM7146857", "Pyruvate metabolism", FALSE) |
            make_rc(d58, "ssgsea_REACTOME_PYRUVATE", "GSM7146858", NULL, TRUE)) +
  plot_layout(widths = c(1, 1, 1, 1), guides = "collect") &
  theme(legend.position = "bottom", legend.justification = "center")

p_all <- (top_row / bot_row) + plot_layout(heights = c(0.46, 0.54)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig08", "B", width_in = 12.28, height_in = 3.15)
