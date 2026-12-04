#!/usr/bin/env Rscript
# SFig 1A: 12 frozen discovery cohort/compartment iLISI boxplots (PCA merge blue vs Harmony gold) + exact Wilcoxon P
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "lisi_cells_thin.tsv"))
dt[, stage_lbl := ifelse(stage == "merge", "PCA", "Harmony")]
dt[, stage_lbl := factor(stage_lbl, levels = c("PCA", "Harmony"))]

ds_ord <- c(
  "E-MTAB-8207_PB", "GSE205095_PB", "GSE152805_Synovium", "GSE155527_Synovium",
  "GSE161500_Synovium", "GSE181082_Synovium", "GSE200815_Synovium", "GSE207633_PB",
  "GSE211783_PB", "GSE216883_Synovium", "E-MTAB-10948_PB", "E-MTAB-10948_Synovium"
)
ds_ord <- ds_ord[ds_ord %in% unique(dt$dataset)]
pal_st <- c("PCA" = "#1F78B4", "Harmony" = "#E6B800")

make_one <- function(ds_name) {
  sub <- dt[dataset == ds_name & is.finite(iLISI)]
  wp <- suppressWarnings(wilcox.test(iLISI ~ stage_lbl, data = sub)$p.value)
  yr <- range(sub$iLISI, na.rm = TRUE)
  yspan <- max(diff(yr), 0.15)
  yb <- yr[2] + 0.08 * yspan
  tk <- 0.03 * yspan
  short_t <- sub("_Synovium$", "_syn", sub("_PB$", "_PB", ds_name))

  ggplot(sub, aes(x = stage_lbl, y = iLISI, colour = stage_lbl)) +
    geom_boxplot(width = 0.56, fill = "white", linewidth = 0.48, outlier.size = 0.55, outlier.alpha = 0.70) +
    annotate("segment", x = c(1, 1, 2), xend = c(2, 1, 2), y = c(yb, yb, yb), yend = c(yb, yb - tk, yb - tk),
             colour = "#111111", linewidth = 0.36) +
    annotate("text", x = 1.5, y = yb + 0.07 * yspan, label = fmt_p_expr(wp), parse = TRUE,
             family = JTM_FONT, size = 2.30, colour = "#111111") +
    scale_colour_manual(values = pal_st, guide = "none") +
    scale_y_continuous(breaks = pretty_breaks(n = 4)) +
    coord_cartesian(ylim = c(yr[1] - 0.04 * yspan, yr[2] + 0.24 * yspan)) +
    labs(title = short_t, x = NULL, y = NULL) +
    theme_jtm_open(base_size = 8.0) +
    theme(
      plot.title = element_text(size = 8.2, face = "bold", hjust = 0.5, margin = margin(b = 1)),
      axis.text.x = element_blank(),
      axis.text.y = element_text(size = 7.2, face = "bold"),
      plot.margin = margin(6, 5, 4, 5)
    )
}

plist <- lapply(ds_ord, make_one)

# Compact bottom-right PCA / Harmony legend strip
leg_df <- data.frame(x = c(1, 2), y = c(1, 1), stage = factor(c("PCA", "Harmony"), levels = c("PCA", "Harmony")))
p_leg <- ggplot(leg_df, aes(x = stage, y = y, colour = stage)) +
  geom_boxplot(width = 0.4, fill = "white", linewidth = 0.55) +
  scale_colour_manual(values = pal_st, name = NULL) +
  theme_void(base_family = JTM_FONT) +
  theme(legend.position = "bottom", legend.direction = "horizontal",
        legend.text = element_text(family = JTM_FONT, face = "bold", size = 8.4))
leg_grob <- cowplot::get_legend(p_leg)

y_lbl <- ggplot() +
  annotate("text", x = 0.5, y = 0.5, label = "Local Inverse Simpson's Index", angle = 90,
           family = JTM_FONT, fontface = "bold", size = 3.2, colour = "#111111") +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void()

grid_p <- wrap_plots(plist, ncol = 4, nrow = 3)
main_g <- (y_lbl | grid_p) + plot_layout(widths = c(0.035, 0.965))
p_all  <- (main_g / patchwork::wrap_elements(leg_grob)) + plot_layout(heights = c(0.92, 0.08)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig01", "A", width_in = 9.35, height_in = 6.00)
