# src/panels/fig10/fig10_A.R — 500-tree Random Forest OOB error convergence curve
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave4.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig10_rf500_oob_error.tsv"), check.names = FALSE)

p <- ggplot(df, aes(x = tree, y = oob_mse)) +
  geom_line(colour = COL_10A_LINE, linewidth = 1.65) +
  scale_x_continuous(limits = c(0, 510), breaks = seq(0, 500, 100), expand = c(0.02, 0.02)) +
  scale_y_continuous(breaks = seq(0.020, 0.040, 0.005), labels = fmt_num_axis(3),
                     expand = expansion(mult = c(0.06, 0.06))) +
  labs(x = "Number of trees", y = "Error rate") +
  theme_sun_box() +
  theme(
    panel.border = element_rect(colour = INK_BLACK, fill = NA, linewidth = 0.80),
    axis.title   = element_text(size = 10.4, colour = INK_BLACK),
    axis.text.x  = element_text(size = 8.8, colour = INK_BLACK),
    axis.text.y  = element_text(size = 8.6, colour = INK_BLACK, angle = 90, hjust = 0.5),
    plot.margin  = margin(14, 10, 6, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig10", "fig10_A.pdf"), 3.16, 3.68)
