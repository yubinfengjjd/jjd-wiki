# src/panels/fig07/fig07_H.R — Grouped bar chart of 4 COSMIC signature proportions with exact frozen BH q stars
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07h_cosmic_group_stats.tsv"), check.names = FALSE)
sig_ord <- c("COSMIC_5", "COSMIC_12", "COSMIC_6", "COSMIC_22")
st <- st[match(sig_ord, st$signature), , drop = FALSE]

long_df <- tidyr::pivot_longer(
  st[, c("signature", "mean_prop_low", "mean_prop_high")],
  cols = c("mean_prop_low", "mean_prop_high"),
  names_to = "grp", values_to = "prop"
) %>%
  mutate(
    signature = factor(signature, levels = sig_ord),
    group = factor(ifelse(grp == "mean_prop_low", "MBDS-low", "MBDS-high"),
                   levels = c("MBDS-low", "MBDS-high"))
  )

ann <- data.frame(
  signature = factor(st$signature, levels = sig_ord),
  y = pmax(st$mean_prop_low, st$mean_prop_high) + 0.032,
  lbl = st$star_prop
)

p <- ggplot(long_df, aes(x = signature, y = prop, fill = group)) +
  geom_col(position = position_dodge(width = 0.72), width = 0.64, colour = NA) +
  geom_text(data = ann, aes(x = signature, y = y, label = lbl),
            inherit.aes = FALSE, fontface = "bold", size = 8.4 / ggplot2::.pt, colour = INK_BLACK) +
  scale_fill_manual(values = c("MBDS-low" = "#2B6A99", "MBDS-high" = "#E56B24"), name = NULL) +
  scale_y_continuous(limits = c(0, 0.68), breaks = seq(0, 0.6, 0.15),
                     labels = fmt_num_axis(2), expand = c(0, 0)) +
  labs(x = NULL, y = "Proportion") +
  theme_sun_classic() +
  theme(
    axis.text.x  = element_text(angle = 35, hjust = 1, vjust = 1, size = 7.4, colour = INK_BLACK),
    axis.text.y  = element_text(size = 7.6, colour = INK_BLACK),
    axis.title.y = element_text(size = 8.6, colour = INK_BLACK),
    legend.position = c(0.76, 0.88),
    legend.key.height = unit(8, "pt"),
    legend.key.width  = unit(8, "pt"),
    legend.text = element_text(size = 7.2, colour = INK_BLACK),
    plot.margin = margin(14, 6, 2, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_H.pdf"), 2.58, 2.45)
