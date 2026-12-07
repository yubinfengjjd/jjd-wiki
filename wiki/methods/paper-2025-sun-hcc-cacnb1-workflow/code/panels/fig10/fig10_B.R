# src/panels/fig10/fig10_B.R — Top 10 Cancer Hallmark importance horizontal bar chart (%IncMSE)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave4.R"))

suppressPackageStartupMessages(library(grid))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig10_rf500_hallmark_importance.tsv"), check.names = FALSE)
df <- df[order(df$rank), , drop = FALSE]
df$hallmark <- factor(df$hallmark, levels = rev(df$hallmark))
df$bar_col  <- PAL_10B_BARS[df$rank]
df$txt_col  <- ifelse(df$rank <= 2, "white", INK_BLACK)
df$txt_face <- ifelse(df$rank == 1, "bold", "plain")

p <- ggplot(df, aes(x = importance_inc_mse, y = hallmark, fill = hallmark)) +
  geom_col(width = 0.84, colour = NA, show.legend = FALSE) +
  geom_text(
    aes(x = 3.0, label = as.character(hallmark), colour = txt_col, fontface = txt_face),
    hjust = 0, vjust = 0.5, size = 8.0 / ggplot2::.pt, show.legend = FALSE
  ) +
  scale_fill_manual(values = setNames(df$bar_col, as.character(df$hallmark)), guide = "none") +
  scale_colour_identity() +
  scale_x_continuous(limits = c(0, 130), breaks = seq(0, 120, 30), expand = c(0, 0)) +
  scale_y_discrete(expand = c(0.06, 0.06)) +
  labs(x = "Importance", y = "Cancer hallmark ranking") +
  theme_sun_classic() +
  theme(
    axis.line.x  = element_line(colour = INK_BLACK, linewidth = 0.80,
                                arrow = grid::arrow(length = unit(4.5, "pt"), type = "closed")),
    axis.line.y  = element_line(colour = INK_BLACK, linewidth = 0.80,
                                arrow = grid::arrow(length = unit(4.5, "pt"), type = "closed")),
    axis.ticks.y = element_blank(),
    axis.text.y  = element_blank(),
    axis.title   = element_text(size = 10.0, colour = INK_BLACK),
    axis.text.x  = element_text(size = 8.4, colour = INK_BLACK),
    plot.margin  = margin(14, 10, 6, 10)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig10", "fig10_B.pdf"), 2.48, 3.68)
