# Atomic Panel Script: Fig 5I — 8-gene Mural pseudotime dynamic curves (monocle3 + mgcv::gam)
# Native pkg: mgcv::gam + ggplot2 (L1; strictly locked primary smoother per plan.md rev 7)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(cowplot)
})

df <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "pvl_fig5i_gam_curves.tsv"),
                 check.names = FALSE)
genes8 <- c("COL6A3", "MUSTN1", "SORBS2", "CCL21", "NET1", "THY1", "RERGL", "MYH11")

plots <- lapply(genes8, function(g) {
  d <- df %>% filter(gene == g) %>% arrange(pseudotime)
  d$lo <- pmax(d$fit - 1.96 * d$se, 0)
  d$hi <- d$fit + 1.96 * d$se
  ggplot(d, aes(x = pseudotime, y = fit)) +
    geom_ribbon(aes(ymin = lo, ymax = hi), fill = "#A8D8C2", alpha = 0.45) +
    geom_line(colour = "#4D9E7A", linewidth = 1.05) +
    scale_x_continuous(n.breaks = 4) +
    scale_y_continuous(n.breaks = 4) +
    labs(title = g, x = "Pseudotime", y = NULL) +
    theme_bw(base_size = 8.5) +
    theme(
      plot.title = element_text(hjust = 0.5, size = 9.5, colour = "#111111", margin = margin(b = 2)),
      panel.border = element_rect(colour = "#111111", fill = NA, linewidth = 0.65),
      panel.grid = element_blank(),
      axis.text = element_text(size = 7.6, colour = "#111111"),
      axis.title.x = element_text(size = 8.0, colour = "#111111", margin = margin(t = 1)),
      axis.ticks = element_line(colour = "#111111", linewidth = 0.45),
      plot.margin = margin(3, 5, 3, 4)
    )
})

p_all <- plot_grid(plotlist = plots, ncol = 2, nrow = 4)
save_panel_outputs(plot_obj = p_all, fig_id = "fig05", panel_id = "I", width_in = 3.55, height_in = 6.52)
cat("[DONE] fig05_I\n")
