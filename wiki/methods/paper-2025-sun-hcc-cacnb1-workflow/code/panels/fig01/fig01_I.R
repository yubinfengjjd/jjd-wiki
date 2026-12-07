# src/panels/fig01/fig01_I.R — Stroma score (xCell) bordered violin + inner boxplot
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_fibrosis_features.tsv"), check.names = FALSE)
st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_fibrosis_features_stats.tsv"), check.names = FALSE)
p_val <- st$wilcox_p[st$feature == "StromaScore_xCell"][1]
star_lbl <- p_to_star(p_val, "#")

df$cluster <- factor(df$cluster, levels = c("MBC1", "MBC2"))

p <- ggplot(df, aes(x = cluster, y = StromaScore_xCell)) +
  geom_violin(aes(fill = cluster), colour = INK_BLACK, linewidth = 0.55, width = 0.76, trim = FALSE, show.legend = FALSE) +
  scale_fill_manual(values = PAL_MBC_STROMA_V, guide = "none") +
  ggnewscale::new_scale_fill() +
  geom_boxplot(aes(fill = cluster), width = 0.18, outlier.shape = NA, colour = INK_BLACK, linewidth = 0.50, show.legend = FALSE) +
  scale_fill_manual(values = c(MBC1 = "#5C9F1C", MBC2 = "#D92B50"), guide = "none") +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.03, 0.06))) +
  labs(title = star_lbl, x = NULL, y = "Stroma score (xCell)") +
  theme_sun_box() +
  theme(
    plot.title = element_text(size = 11.2, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(size = 9.0, colour = INK_BLACK),
    plot.margin = margin(4, 4, 4, 4)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_I.pdf"), 1.92, 2.45)
