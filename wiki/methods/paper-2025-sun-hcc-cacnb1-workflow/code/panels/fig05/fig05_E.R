# src/panels/fig05/fig05_E.R — COL1A2 & MYH11 precomputed LOESS curves (Plan A strict zero on-the-fly LOESS)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05e_loess_curves.tsv"), check.names = FALSE)
pt_rng <- range(df$pseudotime, na.rm = TRUE)
y_max  <- max(df$ci_high, na.rm = TRUE)

p <- ggplot(df, aes(x = pseudotime, y = fit, colour = gene)) +
  geom_ribbon(aes(ymin = ci_low, ymax = ci_high, group = gene),
              fill = "#A8A8A8", colour = NA, alpha = 0.25, show.legend = FALSE) +
  geom_line(linewidth = 1.25, show.legend = FALSE) +
  annotate("text", x = pt_rng[1] + 0.05 * diff(pt_rng), y = y_max * 0.86,
           label = "COL1A2", colour = "#2E6BE6", fontface = "bold", hjust = 0, size = 9.0 / ggplot2::.pt) +
  annotate("text", x = pt_rng[1] + 0.05 * diff(pt_rng), y = y_max * 0.30,
           label = "MYH11", colour = "#C82423", fontface = "bold", hjust = 0, size = 9.0 / ggplot2::.pt) +
  scale_colour_manual(values = c(COL1A2 = "#2E6BE6", MYH11 = "#C82423"), guide = "none") +
  scale_x_continuous(labels = fmt_num_axis()) +
  scale_y_continuous(labels = fmt_num_axis()) +
  labs(title = "HSC-like \u2192 MFB-like", x = "Pseudotime", y = "Expression (log-norm)") +
  theme_sun_classic() +
  theme(
    axis.line.x = element_line(colour = INK_BLACK, linewidth = LWD_AXIS,
                               arrow = grid::arrow(length = unit(5, "pt"), type = "closed")),
    plot.title  = element_text(size = 9.6, colour = INK_BLACK, hjust = 0.5, margin = margin(b = 4)),
    plot.margin = margin(10, 6, 4, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_E.pdf"), 2.34, 2.75)
