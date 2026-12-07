# src/panels/fig05/fig05_H.R — N_Glycan_Biosynthesis vs Pseudotime (precomputed LOESS, enlarged orig dots, zero H collision)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

df  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_nglycan_pseudotime.tsv"), check.names = FALSE)
st  <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_nglycan_stats.tsv"), check.names = FALSE)
lss <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05h_nglycan_loess.tsv"), check.names = FALSE)

df$state_short <- ifelse(grepl("^HSC", df$cell_state), "HSC",
                  ifelse(grepl("^MFB", df$cell_state), "MFB", "Intermediate"))
df$state_short <- factor(df$state_short, levels = c("HSC", "Intermediate", "MFB"))

r_val <- st$pearson_r[1]
p_val <- st$pearson_p[1]
stat_lbl <- fmt_minus(sprintf("r = %.3f\n%s", r_val, fmt_p_display(p_val)))

# Enlarged dot size=2.05 (~4.9pt diameter matching 400-DPI original 5H); precomputed LOESS (zero geom_smooth)
p <- ggplot(df, aes(x = pseudotime, y = N_Glycan_Biosynthesis, colour = state_short)) +
  geom_point(size = 2.05, alpha = 0.86, shape = 16) +
  geom_ribbon(data = lss, aes(x = pseudotime, ymin = ci_low, ymax = ci_high),
              inherit.aes = FALSE, fill = "#AAAAAA", colour = NA, alpha = 0.30) +
  geom_line(data = lss, aes(x = pseudotime, y = fit),
            inherit.aes = FALSE, colour = "#333333", linewidth = 0.90) +
  annotate("text", x = Inf, y = Inf, label = stat_lbl, hjust = 1.08, vjust = 1.02,
           size = 8.2 / ggplot2::.pt, colour = INK_BLACK, lineheight = 1.10) +
  scale_colour_manual(values = c(HSC = "#1FB835", Intermediate = "#F8766D", MFB = "#5C9EFF"), name = NULL) +
  scale_x_continuous(labels = fmt_num_axis()) +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.05, 0.25))) +
  labs(x = "Pseudotime", y = "N_Glycan_Biosynthesis") +
  theme_sun_classic() +
  theme(
    axis.line.x = element_line(colour = INK_BLACK, linewidth = LWD_AXIS,
                               arrow = grid::arrow(length = unit(4.5, "pt"), type = "closed")),
    axis.title = element_text(size = 8.2, colour = INK_BLACK),
    axis.text  = element_text(size = 7.4, colour = INK_BLACK),
    legend.position = "bottom",
    legend.text = element_text(size = 7.2, colour = INK_BLACK),
    legend.key.width = unit(7, "pt"),
    legend.margin = margin(-4, 0, 0, 0),
    plot.margin = margin(16, 4, 2, 18)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_H.pdf"), 2.42, 2.02)
