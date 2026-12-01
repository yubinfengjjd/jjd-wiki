# Atomic Panel Script: Fig 2F — CAF Differentiation state (Diffusion Map) + quantitative monocle3 trajectory arcs [T3 R2]
# Native pkg: destiny::DiffusionMap + monocle3 pseudotime + ggplot2 (L2)
# Strictly data-traceable: 2,500 cells 100%-matched between caf_diffusionmap.tsv (DC1_embedded, DC2_embedded) & caf_monocle3_pseudotime.tsv.

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

dm_tab <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "caf_diffusionmap.tsv"), check.names = FALSE)
pt_tab <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "caf_monocle3_pseudotime.tsv"), check.names = FALSE)

df <- inner_join(dm_tab, pt_tab, by = "cell_id") %>%
  filter(is.finite(DC1_embedded), is.finite(DC2_embedded), is.finite(pseudotime)) %>%
  mutate(
    DC1 = as.numeric(DC1_embedded),
    DC2 = as.numeric(DC2_embedded),
    paper_label = factor(paper_label, levels = FIB_PAPER_ORDER),
    num_id = as.integer(paper_label)
  )

# Quantitative monotone pseudotime trajectory along the CAF arch (12 equal-count pseudotime bins)
# Split cleanly at the arch apex (bin with max median DC2, med_pt ~13.3: C6_iFib_NFKB1) into 2 monotone legs
bins_df <- df %>%
  mutate(pt_bin = ntile(pseudotime, 12)) %>%
  group_by(pt_bin) %>%
  summarise(
    med_pt = median(pseudotime),
    DC1 = median(DC1),
    DC2 = median(DC2),
    n = n(),
    .groups = "drop"
  ) %>%
  arrange(med_pt)

apex_idx <- which.max(bins_df$DC2)
leg1 <- bins_df[1:apex_idx, , drop = FALSE]           # ascending leg (pt 0.5 -> ~13.3)
leg2 <- bins_df[apex_idx:nrow(bins_df), , drop = FALSE] # descending leg (pt ~13.3 -> 34.1)

# Offset dashed arcs slightly outward from manifold ridge for clean legibility without hiding cells
dx <- diff(range(df$DC1)); dy <- diff(range(df$DC2))
leg1_off <- leg1 %>% mutate(DC1 = DC1 + 0.032 * dx, DC2 = DC2 + 0.015 * dy)
leg2_off <- leg2 %>% mutate(DC1 = DC1 - 0.032 * dx, DC2 = DC2 + 0.015 * dy)

cents <- df %>% group_by(paper_label, num_id) %>%
  summarise(DC1 = median(DC1), DC2 = median(DC2), .groups = "drop")

xr <- range(df$DC1, na.rm = TRUE)
yr <- range(df$DC2, na.rm = TRUE)

p <- ggplot(df, aes(DC1, DC2, colour = paper_label)) +
  geom_point(size = 0.85, alpha = 0.86, stroke = 0) +
  geom_path(data = leg1_off, aes(DC1, DC2), inherit.aes = FALSE,
            colour = "#E67E22", linetype = "dashed", linewidth = 0.80,
            arrow = arrow(length = unit(0.14, "cm"), type = "closed", ends = "last")) +
  geom_path(data = leg2_off, aes(DC1, DC2), inherit.aes = FALSE,
            colour = "#2A9D8F", linetype = "dashed", linewidth = 0.80,
            arrow = arrow(length = unit(0.14, "cm"), type = "closed", ends = "last")) +
  geom_text(data = cents, aes(label = num_id), colour = "#111111", size = 3.0, fontface = "bold", show.legend = FALSE) +
  scale_colour_manual(values = PAL_FIB, drop = FALSE) +
  labs(title = "Differentiation state (Diffusion Map)") +
  theme_void(base_size = 10) +
  theme(
    plot.title = element_text(hjust = 0.5, size = 10.0, colour = "#111111", margin = margin(b = 2)),
    legend.position = "none",
    plot.margin = margin(4, 6, 8, 8)
  )

p <- add_corner_l_axes(p, xr, yr, xlab = "DC_1", ylab = "DC_2", frac = 0.22, text_size = 2.7, lwd = 0.6)

save_panel_outputs(plot_obj = p, fig_id = "fig02", panel_id = "F", width_in = 3.08, height_in = 3.35)
cat(sprintf("[DONE] fig02_F (T3 R2: n=%d, apex_bin=%d pt=%.2f)\n", nrow(df), apex_idx, bins_df$med_pt[apex_idx]))
