# src/panels/fig03/fig03_B.R — Native ggridges AUC density distribution across 9 GMM clusters
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

suppressPackageStartupMessages(library(ggridges))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_gmm_65535_models.tsv"), check.names = FALSE)
# C1 at top, C9 at bottom matching original Fig 3B
df$gmm_cluster <- factor(df$gmm_cluster, levels = rev(paste0("C", 1:9)))

p <- ggplot(df, aes(x = auc_apparent, y = gmm_cluster, fill = after_stat(density))) +
  ggridges::geom_density_ridges_gradient(
    scale = 2.0,
    rel_min_height = 0.005,
    colour = "#333333",
    linewidth = 0.38
  ) +
  scale_fill_gradientn(
    colours = PAL_RIDGE_SPECTRAL,
    name = "density",
    guide = guide_colorbar(
      barwidth  = unit(9.5, "pt"),
      barheight = unit(82, "pt"),
      ticks = FALSE,
      frame.colour = NA
    )
  ) +
  scale_x_continuous(
    limits = c(0.49, 0.92),
    breaks = seq(0.5, 0.9, by = 0.1),
    labels = sprintf("%.1f", seq(0.5, 0.9, by = 0.1)),
    expand = c(0.02, 0)
  ) +
  scale_y_discrete(expand = expansion(add = c(0.4, 1.3))) +
  labs(title = "AUCs distribution in each cluster", x = "AUC", y = NULL) +
  theme_sun_box() +
  theme(
    panel.background   = element_rect(fill = BG_RIDGE, colour = NA),
    panel.grid.major.y = element_line(colour = "#CCCCCC", linewidth = 0.35),
    axis.ticks.y       = element_blank(),
    legend.position    = "right",
    legend.justification = "top",
    legend.title       = element_text(size = 8.8, colour = INK_BLACK),
    legend.text        = element_text(size = 8.0, colour = INK_BLACK),
    plot.title         = element_text(size = 10.8, hjust = 0.5)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig03", "fig03_B.pdf"), 3.55, 3.70)
