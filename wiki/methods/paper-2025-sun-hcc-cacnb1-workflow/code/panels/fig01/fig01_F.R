# src/panels/fig01/fig01_F.R — Top 10 significantly upregulated metabolic pathways in MBC2
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

scores <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_metab114_scores.tsv"), check.names = FALSE)
stats  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_metab114_stats.tsv"), check.names = FALSE)

top10 <- stats %>%
  filter(diff_MBC2_minus_MBC1 > 0) %>%
  arrange(desc(diff_MBC2_minus_MBC1), wilcox_p) %>%
  slice_head(n = 10) %>%
  arrange(pathway) %>%
  mutate(star = p_to_star(wilcox_p, "#"))

wrap_pw <- function(x) {
  sapply(x, function(s) {
    if (nchar(s) <= 26) return(s)
    parts <- strsplit(s, "_")[[1]]
    mid <- ceiling(length(parts) / 2)
    paste0(paste(parts[1:mid], collapse = "_"), "\n", paste(parts[(mid + 1):length(parts)], collapse = "_"))
  }, USE.NAMES = FALSE)
}

top10$label <- wrap_pw(top10$pathway)
sub_df <- scores %>%
  filter(pathway %in% top10$pathway) %>%
  left_join(top10[, c("pathway", "label")], by = "pathway") %>%
  mutate(
    label   = factor(label, levels = top10$label),
    cluster = factor(cluster, levels = c("MBC1", "MBC2"))
  )

star_df <- top10 %>%
  mutate(label = factor(label, levels = top10$label), y = 3.25)

p <- ggplot(sub_df, aes(x = label, y = score_z, fill = cluster)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "#888888", linewidth = 0.45) +
  geom_violin(
    aes(fill = cluster),
    position = position_dodge(width = 0.78),
    colour = NA, alpha = 0.34, width = 0.72, trim = TRUE, scale = "width",
    show.legend = FALSE
  ) +
  geom_boxplot(
    position = position_dodge(width = 0.78),
    width = 0.32, notch = TRUE, notchwidth = 0.55,
    outlier.shape = NA, colour = INK_BLACK, linewidth = 0.42
  ) +
  geom_text(
    data = star_df, aes(x = label, y = y, label = star),
    inherit.aes = FALSE, fontface = "bold", size = 9.8 / ggplot2::.pt, colour = INK_BLACK
  ) +
  scale_fill_manual(values = PAL_MBC, name = NULL) +
  scale_y_continuous(breaks = c(-2, 0, 2), labels = fmt_num_axis()) +
  coord_cartesian(ylim = c(-2.8, 3.65)) +
  labs(title = "Upregulated in MBC2", x = NULL, y = NULL) +
  theme_sun_box() +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.4, colour = INK_BLACK, lineheight = 0.90),
    plot.title  = element_text(size = 10.6, hjust = 0.5),
    legend.position = "right",
    legend.key.height = unit(14, "pt"),
    legend.key.width  = unit(11, "pt"),
    legend.text = element_text(size = 9.0, colour = INK_BLACK),
    plot.margin = margin(4, 4, 4, 20)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_F.pdf"), 5.28, 3.45)
