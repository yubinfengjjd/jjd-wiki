# src/panels/fig05/fig05_I.R — N_Glycan_Biosynthesis across 3 states raincloud + frozen Kruskal star
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

suppressPackageStartupMessages(library(gghalves))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_nglycan_pseudotime.tsv"), check.names = FALSE)
st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_nglycan_stats.tsv"), check.names = FALSE)
star_lbl <- p_to_star(st$kruskal_p[1], "ns")

df$state_short <- ifelse(grepl("^HSC", df$cell_state), "HSC",
                  ifelse(grepl("^MFB", df$cell_state), "MFB", "Intermediate"))
df$state_short <- factor(df$state_short, levels = c("HSC", "Intermediate", "MFB"))
set.seed(42)
df$x_jit <- as.numeric(df$state_short) - 0.14 + runif(nrow(df), -0.10, 0.10)

y_max <- max(df$N_Glycan_Biosynthesis, na.rm = TRUE)
y_min <- min(df$N_Glycan_Biosynthesis, na.rm = TRUE)
y_span <- diff(c(y_min, y_max))

p <- ggplot(df, aes(x = state_short, y = N_Glycan_Biosynthesis)) +
  gghalves::geom_half_violin(
    aes(fill = state_short),
    side = "r", position = position_nudge(x = 0.08),
    colour = NA, alpha = 0.55, width = 0.60, trim = TRUE, show.legend = FALSE
  ) +
  geom_point(aes(x = x_jit, y = N_Glycan_Biosynthesis, colour = state_short),
             size = 0.80, alpha = 0.78, shape = 16, show.legend = FALSE) +
  geom_boxplot(aes(fill = state_short), width = 0.24, outlier.shape = NA,
               colour = INK_BLACK, linewidth = 0.45, show.legend = FALSE) +
  annotate("segment", x = 1, xend = 3, y = y_max + 0.08 * y_span, yend = y_max + 0.08 * y_span,
           colour = INK_BLACK, linewidth = 0.55) +
  annotate("text", x = 2, y = y_max + 0.13 * y_span, label = star_lbl,
           fontface = "bold", size = 10.2 / ggplot2::.pt, colour = INK_BLACK, vjust = 0) +
  scale_fill_manual(values = c(HSC = "#1FB835", Intermediate = "#F8766D", MFB = "#5C9EFF"), guide = "none") +
  scale_colour_manual(values = c(HSC = "#1FB835", Intermediate = "#F8766D", MFB = "#5C9EFF"), guide = "none") +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.05, 0.04))) +
  coord_cartesian(ylim = c(y_min - 0.06 * y_span, y_max + 0.28 * y_span), clip = "off") +
  labs(x = NULL, y = "N_Glycan_Biosynthesis") +
  theme_sun_classic() +
  theme(
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    axis.title.y = element_text(size = 8.4, colour = INK_BLACK),
    axis.text.y  = element_text(size = 7.6, colour = INK_BLACK),
    plot.margin = margin(12, 5, 4, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_I.pdf"), 2.42, 1.64)
