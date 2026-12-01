# Atomic Panel Script: Fig 2G — CAF Differentiation state (scTour latent pseudotime + velocity field) [Round 2]
# Native pkg: sctour output + ggplot2 (L2); uses ALL 2,500 cells in native scTour latent_1/latent_2 + vf_1/vf_2

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(viridis)
  library(cowplot)
})

tr <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "caf_sctour_trajectory.tsv"),
                 check.names = FALSE)
df <- tr %>% filter(is.finite(latent_1), is.finite(latent_2), is.finite(sctour_ptime))

# Smooth velocity grid over ALL 2,500 scTour cells using native vf_1, vf_2 vector field
nbins <- 14
df$bx <- cut(df$latent_1, breaks = nbins, labels = FALSE)
df$by <- cut(df$latent_2, breaks = nbins, labels = FALSE)

dx_span <- diff(range(df$latent_1))
dy_span <- diff(range(df$latent_2))

grid_df <- df %>%
  group_by(bx, by) %>%
  summarise(
    x = mean(latent_1), y = mean(latent_2),
    vx = mean(vf_1, na.rm = TRUE), vy = mean(vf_2, na.rm = TRUE),
    n = n(), .groups = "drop"
  ) %>%
  filter(n >= 5) %>%
  mutate(
    spd = sqrt(vx^2 + vy^2),
    ux = ifelse(spd > 1e-6, vx / spd, 0),
    uy = ifelse(spd > 1e-6, vy / spd, 0),
    xend = x + ux * dx_span * 0.055,
    yend = y + uy * dy_span * 0.055
  ) %>%
  filter(spd > 1e-6)

p_main <- ggplot(df, aes(latent_1, latent_2, colour = sctour_ptime)) +
  geom_point(size = 0.85, alpha = 0.85, stroke = 0) +
  geom_segment(
    data = grid_df, aes(x = x, y = y, xend = xend, yend = yend),
    inherit.aes = FALSE, colour = "#111111", linewidth = 0.42,
    arrow = arrow(length = unit(0.085, "cm"), type = "closed")
  ) +
  scale_colour_viridis_c(option = "viridis", direction = -1) +
  labs(title = "Differentiation state (scTour)") +
  theme_void(base_size = 10) +
  theme(
    plot.title = element_text(hjust = 0.5, size = 10.0, colour = "#111111", margin = margin(b = 2)),
    legend.position = "none",
    plot.margin = margin(4, 4, 2, 4)
  )

bar_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_bar <- ggplot(bar_df, aes(x, y, fill = x)) +
  geom_tile() +
  annotate("rect", xmin = 0, xmax = 1, ymin = 0.5, ymax = 1.5, fill = NA, colour = "#111111", linewidth = 0.7) +
  scale_fill_viridis_c(option = "viridis", direction = -1) +
  coord_cartesian(xlim = c(-0.25, 1.25), ylim = c(0.35, 1.65)) +
  theme_void() + theme(legend.position = "none", plot.margin = margin(0, 8, 2, 8))

p_all <- plot_grid(p_main, p_bar, ncol = 1, rel_heights = c(0.88, 0.12))
save_panel_outputs(plot_obj = p_all, fig_id = "fig02", panel_id = "G", width_in = 3.14, height_in = 3.35)
cat("[DONE] fig02_G (Round 2)\n")
