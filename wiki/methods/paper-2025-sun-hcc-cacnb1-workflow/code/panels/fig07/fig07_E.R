# src/panels/fig07/fig07_E.R — CTNNB1 WT vs Mut MBDS boxplot + jitter (frozen Wilcoxon p=4.27e-16)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave3.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig07_ctnnb1_wt_mut_mbds.tsv"), check.names = FALSE)
df$ctnnb1_status <- factor(df$ctnnb1_status, levels = c("WT", "Mut"))
star_lbl <- p_to_star(df$p_value[1], "ns")

y_rng <- range(df$mbds_score, na.rm = TRUE)
y_brk <- y_rng[2] + 0.08 * diff(y_rng)

set.seed(42)
p <- ggplot(df, aes(x = ctnnb1_status, y = mbds_score, fill = ctnnb1_status)) +
  geom_jitter(aes(fill = ctnnb1_status), shape = 21, width = 0.16, size = 1.15,
              colour = "#222222", stroke = 0.25, alpha = 0.78, show.legend = FALSE) +
  geom_boxplot(width = 0.52, outlier.shape = NA, colour = INK_BLACK, linewidth = 0.55,
               alpha = 0.72, show.legend = FALSE) +
  annotate("segment", x = 1, xend = 2, y = y_brk, yend = y_brk, colour = INK_BLACK, linewidth = 0.65) +
  annotate("text", x = 1.5, y = y_brk + 0.05 * diff(y_rng), label = star_lbl,
           fontface = "bold", size = 10.0 / ggplot2::.pt, colour = INK_BLACK) +
  scale_fill_manual(values = c(WT = "#4E79B7", Mut = "#F29C2B"), guide = "none") +
  scale_y_continuous(labels = fmt_num_axis(1), expand = expansion(mult = c(0.05, 0.14))) +
  labs(x = "CTNNB1", y = "MBDS") +
  theme_sun_classic() +
  theme(
    axis.title = element_text(size = 8.6, colour = INK_BLACK),
    axis.text  = element_text(size = 8.0, colour = INK_BLACK),
    plot.margin = margin(14, 6, 4, 14)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig07", "fig07_E.pdf"), 1.86, 2.45)
