# src/panels/fig01/fig01_B.R — PCA after ComBat batch correction (centroid spider)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_pca_before_after_combat.tsv"), check.names = FALSE)
df$cohort <- factor(df$cohort, levels = c("GSE135251", "GSE162694", "GSE83452"))

cent <- df %>%
  group_by(cohort) %>%
  summarise(cx = mean(pc1_after), cy = mean(pc2_after), .groups = "drop")

df_seg <- left_join(df, cent, by = "cohort")
v1 <- round(df$var_pc1_after[1], 1)
v2 <- round(df$var_pc2_after[1], 1)

p <- ggplot(df_seg, aes(x = pc1_after, y = pc2_after, colour = cohort, shape = cohort)) +
  geom_hline(yintercept = 0, linetype = "dotted", colour = "#B85C5C", linewidth = 0.55) +
  geom_vline(xintercept = 0, linetype = "dotted", colour = "#B85C5C", linewidth = 0.55) +
  geom_segment(aes(x = cx, y = cy, xend = pc1_after, yend = pc2_after),
               linewidth = LWD_PCA_RAY, alpha = 0.68, show.legend = FALSE) +
  geom_point(size = PCA_PT_SIZE, stroke = 0.50, alpha = 0.88, show.legend = FALSE) +
  scale_colour_manual(values = PAL_PCA_COHORT, guide = "none") +
  scale_shape_manual(values = SHAPE_PCA_COHORT, guide = "none") +
  scale_x_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.08, 0.08))) +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.08, 0.08))) +
  labs(
    title = "PCA after batch correction",
    x = sprintf("Comp 1: %.1f%% variance", v1),
    y = sprintf("Comp 2: %.1f%% variance", v2)
  ) +
  theme_sun_box() +
  theme(plot.title = element_text(size = 10.6, hjust = 0.5))

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_B.pdf"), 2.95, 2.85)
