# src/panels/fig04/fig04_C.R — Ranked 10-cell-type Glutathione metabolism raincloud
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages(library(gghalves))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig04_scrna_umap_meta.tsv"), check.names = FALSE)
ord_ct <- df %>%
  group_by(cell_type) %>%
  summarise(med = median(glutathione_metabolism, na.rm = TRUE), .groups = "drop") %>%
  arrange(desc(med)) %>%
  pull(cell_type)

df$cell_type <- factor(df$cell_type, levels = ord_ct)

# Deterministic jitter sample (up to 160 cells per group for crisp dot density; full 5,565 cells in box+violin)
set.seed(42)
jit_idx <- unlist(lapply(split(seq_len(nrow(df)), df$cell_type), function(ix) {
  if (length(ix) <= 160L) ix else sample(ix, 160L)
}))
df_jit <- df[jit_idx, , drop = FALSE]
df_jit$x_jit <- as.numeric(df_jit$cell_type) + runif(nrow(df_jit), -0.18, 0.18)

p <- ggplot(df, aes(x = cell_type, y = glutathione_metabolism)) +
  gghalves::geom_half_violin(
    aes(fill = cell_type),
    side = "r", position = position_nudge(x = 0.08),
    colour = NA, alpha = 0.55, width = 0.65, trim = TRUE, scale = "width", show.legend = FALSE
  ) +
  geom_point(
    data = df_jit, aes(x = x_jit, y = glutathione_metabolism, fill = cell_type),
    shape = 21, size = 0.70, colour = "#333333", stroke = 0.18, alpha = 0.65, show.legend = FALSE
  ) +
  geom_boxplot(
    aes(fill = cell_type),
    width = 0.28, outlier.shape = NA, colour = INK_BLACK, linewidth = 0.42, show.legend = FALSE
  ) +
  scale_fill_manual(values = PAL_CELLTYPE10, guide = "none") +
  scale_y_continuous(labels = fmt_num_axis(2), expand = expansion(mult = c(0.04, 0.05))) +
  labs(x = NULL, y = "Glutathione metabolism") +
  theme_sun_box() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.6, colour = INK_BLACK),
    axis.text.y = element_text(size = 8.0, colour = INK_BLACK),
    axis.title.y = element_text(size = 9.2, colour = INK_BLACK),
    plot.margin = margin(12, 4, 2, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig04", "fig04_C.pdf"), 2.80, 2.45)
