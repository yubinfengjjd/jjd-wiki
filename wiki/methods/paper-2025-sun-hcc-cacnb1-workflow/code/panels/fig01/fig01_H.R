# src/panels/fig01/fig01_H.R — 13 Innate immune cell types (notched boxplots, MBC1 vs MBC2)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

scores <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_immune28_scores.tsv"), check.names = FALSE)
stats  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_immune28_stats.tsv"), check.names = FALSE)

st_in <- stats %>%
  filter(immune_class == "Innate") %>%
  arrange(wilcox_p) %>%
  mutate(star = p_to_star(wilcox_p, "#"))

sub_df <- scores %>%
  filter(immune_class == "Innate") %>%
  mutate(
    cell_type = factor(cell_type, levels = st_in$cell_type),
    cluster   = factor(cluster, levels = c("MBC1", "MBC2"))
  )

star_df <- st_in %>%
  mutate(cell_type = factor(cell_type, levels = st_in$cell_type), y = 3.18)

p <- ggplot(sub_df, aes(x = cell_type, y = score_z, fill = cluster)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.45) +
  geom_boxplot(
    position = position_dodge(width = 0.74),
    width = 0.62, notch = TRUE, notchwidth = 0.55,
    outlier.shape = NA, colour = INK_BLACK, linewidth = 0.40
  ) +
  geom_text(
    data = star_df, aes(x = cell_type, y = y, label = star),
    inherit.aes = FALSE, fontface = "bold", size = 8.6 / ggplot2::.pt, colour = INK_BLACK
  ) +
  scale_fill_manual(values = PAL_MBC, name = NULL) +
  scale_y_continuous(breaks = c(-2.5, 0, 2.5), labels = fmt_num_axis(1)) +
  coord_cartesian(ylim = c(-2.7, 3.60)) +
  labs(title = "Innate immune cell types", x = NULL, y = NULL) +
  theme_sun_box() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.6, colour = INK_BLACK),
    plot.title  = element_text(size = 10.6, hjust = 0.5),
    legend.position = "right",
    legend.key.height = unit(14, "pt"),
    legend.key.width  = unit(11, "pt"),
    legend.text = element_text(size = 9.0, colour = INK_BLACK),
    plot.margin = margin(4, 4, 4, 8)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_H.pdf"), 5.08, 2.75)
