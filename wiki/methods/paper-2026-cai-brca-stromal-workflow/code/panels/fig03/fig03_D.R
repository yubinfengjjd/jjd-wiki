# Atomic Panel Script: Fig 3D — Immune checkpoint Ligands (ABCA8+ lpFibs) -> Receptors (T cells) paired dotplot
# Native pkg: ggplot2 (L2); strict Average Expression + Percent Expressed (NEVER CellChat prob!)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "fig3d_checkpoint_lr_expr_pct.tsv"),
                 check.names = FALSE)

lig_order <- c("LGALS9", "PVR", "LILRB4", "CD274", "PDCD1LG2", "CD80",
               "CD86", "CD200", "CEACAM1", "TNFRSF14", "CD276", "IDO1")
rec_order <- c("HAVCR2", "LAG3", "TIGIT", "LAIR1", "PDCD1", "CTLA4",
               "CD200R1", "CD209", "BTLA")

# Ligands on C10_lpFib_ABCA8 (unbiased expression & pct); Receptors pooled across CD8+/CD4+ T cells weighted by n_cells
lig_df <- df %>%
  filter(role == "ligand_on_Fib", paper_label_group == "C10_lpFib_ABCA8") %>%
  mutate(gene = factor(gene, levels = lig_order)) %>%
  arrange(gene) %>%
  mutate(x_pos = seq(1, 12, length.out = n()),
         y_pos = 3.30,
         disp_label = ifelse(as.character(gene) == "LGALS9", "LGALS9/3", as.character(gene)))

rec_df <- df %>%
  filter(role == "receptor_on_Tcell", group %in% c("T cells CD8+", "T cells CD4+")) %>%
  group_by(gene) %>%
  summarise(
    mean_expr = weighted.mean(mean_expr, w = n_cells, na.rm = TRUE),
    pct_expressed = weighted.mean(pct_expressed, w = n_cells, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(gene = factor(gene, levels = rec_order)) %>%
  arrange(gene) %>%
  mutate(x_pos = seq(1.3, 11.4, length.out = n()),
         y_pos = 0.70)

# Exact ligand -> receptor directional arrows matching original Fig 3D
pairs_df <- data.frame(
  lig = c("LGALS9", "LGALS9", "PVR", "LILRB4", "CD274", "PDCD1LG2", "CD80", "CD86", "CD200", "CEACAM1", "TNFRSF14"),
  rec = c("HAVCR2", "LAG3",   "TIGIT", "LAIR1", "PDCD1", "PDCD1",   "CTLA4","CTLA4","CD200R1","CD209",  "BTLA"),
  stringsAsFactors = FALSE
) %>%
  left_join(lig_df %>% transmute(lig = as.character(gene), x1 = x_pos), by = "lig") %>%
  left_join(rec_df %>% transmute(rec = as.character(gene), x2 = x_pos), by = "rec")

pts_all <- bind_rows(
  lig_df %>% transmute(x_pos, y_pos, mean_expr, pct_expressed),
  rec_df %>% transmute(x_pos, y_pos, mean_expr, pct_expressed)
)

expr_max <- max(pts_all$mean_expr, 0.5, na.rm = TRUE)

p <- ggplot() +
  # Top strip frame (Ligands)
  annotate("rect", xmin = 0.45, xmax = 12.55, ymin = 2.90, ymax = 3.70,
           fill = "#FFFFFF", colour = "#111111", linewidth = 0.65) +
  # Bottom strip frame (Receptors)
  annotate("rect", xmin = 0.45, xmax = 12.55, ymin = 0.30, ymax = 1.10,
           fill = "#FFFFFF", colour = "#111111", linewidth = 0.65) +
  # Subtle vertical guide lines inside strips
  geom_segment(data = lig_df, aes(x = x_pos, xend = x_pos, y = 2.90, yend = 3.70),
               colour = "#EFEFEF", linewidth = 0.4) +
  geom_segment(data = rec_df, aes(x = x_pos, xend = x_pos, y = 0.30, yend = 1.10),
               colour = "#EFEFEF", linewidth = 0.4) +
  # Strip tick marks
  geom_segment(data = lig_df, aes(x = x_pos, xend = x_pos, y = 2.83, yend = 2.90),
               colour = "#111111", linewidth = 0.5) +
  geom_segment(data = rec_df, aes(x = x_pos, xend = x_pos, y = 1.10, yend = 1.17),
               colour = "#111111", linewidth = 0.5) +
  # Horizontal centerline inside each strip
  annotate("segment", x = 0.45, xend = 12.55, y = 3.30, yend = 3.30, colour = "#E5E5E5", linewidth = 0.4) +
  annotate("segment", x = 0.45, xend = 12.55, y = 0.70, yend = 0.70, colour = "#E5E5E5", linewidth = 0.4) +
  # Dots (Average Expression color, Percent Expressed size)
  geom_point(data = pts_all, aes(x = x_pos, y = y_pos, colour = mean_expr, size = pct_expressed)) +
  # Gene labels in middle corridor (ample clearance from arrows)
  geom_text(data = lig_df, aes(x = x_pos, y = 2.78, label = disp_label),
            angle = 90, hjust = 1, vjust = 0.5, size = 2.45, colour = "#111111") +
  geom_text(data = rec_df, aes(x = x_pos, y = 1.22, label = as.character(gene)),
            angle = 90, hjust = 0, vjust = 0.5, size = 2.45, colour = "#111111") +
  # Directional pairing arrows cleanly centered in corridor
  geom_segment(
    data = pairs_df,
    aes(x = x1, y = 2.15, xend = x2, yend = 1.82),
    colour = "#111111", linewidth = 0.5,
    arrow = arrow(length = unit(0.09, "cm"), type = "closed")
  ) +
  # Left strip labels
  annotate("text", x = 0.28, y = 3.30, label = "Ligands", hjust = 1, size = 3.2, colour = "#111111") +
  annotate("text", x = 0.28, y = 0.70, label = "Receptors", hjust = 1, size = 3.2, colour = "#111111") +
  scale_colour_gradientn(
    name = "Average\nExpression",
    colours = c("#A8B2C1", "#D8C0C0", "#EF8A62", "#D7191C"),
    limits = c(0, expr_max)
  ) +
  scale_size_continuous(
    name = "Percent\nExpressed",
    range = c(1.2, 6.2),
    breaks = c(5, 15, 25)
  ) +
  coord_cartesian(xlim = c(-0.7, 12.75), ylim = c(0.18, 3.82), clip = "off") +
  theme_void(base_size = 9.5) +
  theme(
    legend.position = "right",
    legend.box = "vertical",
    legend.title = element_text(size = 8.4, colour = "#111111"),
    legend.text = element_text(size = 7.8, colour = "#111111"),
    legend.key.height = unit(0.36, "cm"),
    plot.margin = margin(4, 6, 4, 4)
  ) +
  guides(
    colour = guide_colorbar(order = 1, barwidth = unit(0.32, "cm"), barheight = unit(1.6, "cm")),
    size = guide_legend(order = 2, override.aes = list(colour = "#111111"))
  )

save_panel_outputs(plot_obj = p, fig_id = "fig03", panel_id = "D", width_in = 5.62, height_in = 3.90)
cat("[DONE] fig03_D\n")
