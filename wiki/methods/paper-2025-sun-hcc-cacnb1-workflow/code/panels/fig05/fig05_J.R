# src/panels/fig05/fig05_J.R — Metabolic pathway volcano plot (HONEST x-axis: ssGSEA mean difference, NOT Log2FC)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages(library(ggrepel))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_hsc_mfb_metab_diff.tsv"), check.names = FALSE)
df$neg_log10_fdr <- -log10(pmax(df$fdr, 1e-300))

# Top 8 pathways by FDR for clean non-overlapping callouts strictly right of legend
top_lab <- df %>%
  arrange(fdr) %>%
  slice_head(n = 8) %>%
  mutate(
    disp_lbl = ifelse(pathway == "Taurine_and_Hypotaurine_Metabolism",
                      "Taurine_and_\nHypotaurine_Metabolism", pathway),
    lab_col = ifelse(neg_log10_fdr >= 12, "#9B1B20",
              ifelse(neg_log10_fdr >= 8,  "#9E5B00", "#1E5C8A"))
  )

p <- ggplot(df, aes(x = ssgsea_mean_diff, y = neg_log10_fdr)) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "#666666", linewidth = 0.45) +
  geom_hline(yintercept = -log10(0.05), linetype = "dashed", colour = "#666666", linewidth = 0.45) +
  geom_point(aes(colour = neg_log10_fdr, size = neg_log10_fdr), alpha = 0.90, shape = 16) +
  ggrepel::geom_text_repel(
    data = top_lab, aes(x = ssgsea_mean_diff, y = neg_log10_fdr, label = disp_lbl),
    colour = top_lab$lab_col,
    xlim = c(0.008, 0.218),
    size = 4.9 / ggplot2::.pt, lineheight = 0.92,
    box.padding = 0.22, point.padding = 0.14,
    force = 2.6, force_pull = 0.3,
    segment.size = 0.24, segment.colour = "#666666", max.overlaps = 20, show.legend = FALSE, seed = 42
  ) +
  scale_colour_gradientn(
    colours = c("#2C5BA8", "#72B8D4", "#E9DF75", "#B81D24"),
    name = expression(-log[10]*FDR),
    guide = guide_colorbar(
      barwidth = unit(6.2, "pt"),
      barheight = unit(32, "pt"),
      title.position = "top",
      ticks = FALSE,
      frame.colour = NA
    )
  ) +
  scale_size_continuous(range = c(1.0, 3.3), guide = "none") +
  scale_x_continuous(limits = c(-0.18, 0.225), breaks = c(-0.1, 0, 0.1, 0.2), labels = fmt_num_axis(1)) +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.03, 0.10))) +
  labs(
    title = "Enrich in MFB \u2190 | \u2192 Enrich in HSC",
    x = "ssGSEA mean difference\n(HSC \u2212 MFB)",
    y = expression(-log[10](FDR))
  ) +
  theme_sun_box() +
  theme(
    plot.title   = element_text(size = 8.0, face = "bold", colour = INK_BLACK, hjust = 0.5, margin = margin(b = 3)),
    axis.title.x = element_text(size = 8.0, colour = INK_BLACK, lineheight = 1.05),
    axis.title.y = element_text(size = 8.2, colour = INK_BLACK),
    axis.text    = element_text(size = 7.4, colour = INK_BLACK),
    legend.position = c(0.16, 0.64),
    legend.background = element_rect(fill = alpha("white", 0.94), colour = INK_BLACK, linewidth = 0.35),
    legend.title = element_text(size = 6.2, colour = INK_BLACK),
    legend.text  = element_text(size = 6.0, colour = INK_BLACK),
    legend.margin = margin(2, 2.5, 2, 2.5),
    plot.margin = margin(12, 10, 4, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_J.pdf"), 2.48, 2.98)
