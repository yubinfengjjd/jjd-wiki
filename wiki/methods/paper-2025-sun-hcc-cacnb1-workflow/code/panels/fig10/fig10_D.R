# src/panels/fig10/fig10_D.R — 4x8 Facet Grid of All 32 TCGA Solid Tumors (MBDS vs EMT)
# Plan A strict: directly consumes frozen fig10_pancancer_32cancers_mbds_emt.tsv,
# fig10_pancancer_32cancers_corr.tsv, and pre-frozen OLS endpoints fig10d_32cancers_ols_lines.tsv
# (ZERO on-the-fly mean/sd/OLS/lm/geom_smooth/cor.test).
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave4.R"))
source(file.path(p_root, "src", "primitives_wave4.R"))

pts    <- read.delim(file.path(PAPER_ROOT, "data_small", "fig10_pancancer_32cancers_mbds_emt.tsv"), check.names = FALSE)
corr   <- read.delim(file.path(PAPER_ROOT, "data_small", "fig10_pancancer_32cancers_corr.tsv"), check.names = FALSE)
ols_df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig10d_32cancers_ols_lines.tsv"), check.names = FALSE)
corr   <- corr[corr$cancer_type != "ALL_32_SOLID", , drop = FALSE]

cancers <- sort(unique(corr$cancer_type))
pts$cancer_type    <- factor(pts$cancer_type,    levels = cancers)
corr$cancer_type   <- factor(corr$cancer_type,   levels = cancers)
ols_df$cancer_type <- factor(ols_df$cancer_type, levels = cancers)

# Format top-center R and p label per cancer (true minus, clean scientific notation)
fmt_p_facet <- function(p) {
  if (p < 2.2e-16) return("p < 2.2e\u221216")
  if (p < 1e-3) return(fmt_minus(sprintf("p = %.1e", p)))
  if (p < 0.01) return(sprintf("p = %.4f", p))
  sprintf("p = %.2f", p)
}

corr$lbl <- vapply(seq_len(nrow(corr)), function(i) {
  r_s <- fmt_minus(sprintf("R = %.2f", corr$pearson_r[i]))
  p_s <- fmt_p_facet(corr$pearson_p[i])
  paste0(r_s, "\n", p_s)
}, character(1))

p <- ggplot(pts, aes(x = mbds_score, y = emt_score, colour = cancer_type)) +
  geom_point(size = 2.45, alpha = 0.40, shape = 16, show.legend = FALSE) +
  geom_segment(
    data = ols_df, aes(x = x_start, xend = x_end, y = y_start, yend = y_end),
    inherit.aes = FALSE, colour = COL_10_OLS, linewidth = 1.25
  ) +
  geom_text(
    data = corr, aes(x = 0.0, y = 1.25, label = lbl),
    inherit.aes = FALSE, hjust = 0.5, vjust = 1,
    size = 8.4 / ggplot2::.pt, fontface = "italic", colour = INK_BLACK, lineheight = 1.04
  ) +
  facet_wrap(~ cancer_type, nrow = 4, ncol = 8, axes = "all_x", axis.labels = "margins") +
  scale_colour_manual(values = PAL_TCGA32, guide = "none") +
  scale_x_continuous(limits = c(-1.05, 1.05), breaks = c(-1, 0, 1), labels = fmt_num_axis(0)) +
  scale_y_continuous(limits = c(0.0, 1.29), breaks = seq(0, 1.0, 0.25), labels = fmt_num_axis(2)) +
  labs(x = "MBDS", y = "EMT") +
  theme_sun_classic() +
  theme(
    strip.background = element_rect(fill = "white", colour = INK_BLACK, linewidth = 0.80),
    strip.text       = element_text(size = 13.8, face = "plain", colour = INK_BLACK, margin = margin(t = 2.8, b = 2.8)),
    axis.title       = element_text(size = 11.2, colour = INK_BLACK),
    axis.text        = element_text(size = 8.2, colour = INK_BLACK),
    panel.spacing.x  = unit(6.0, "pt"),
    panel.spacing.y  = unit(6.5, "pt"),
    plot.margin      = margin(6, 8, 6, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig10", "fig10_D.pdf"), 10.34, 9.90)
