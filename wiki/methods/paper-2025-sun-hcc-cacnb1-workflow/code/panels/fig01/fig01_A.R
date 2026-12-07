# src/panels/fig01/fig01_A.R — PCA before ComBat batch correction (centroid spider)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_pca_before_after_combat.tsv"), check.names = FALSE)
df$cohort <- factor(df$cohort, levels = c("GSE135251", "GSE162694", "GSE83452"))

# Sign-invariant PC1 reflection so GSE83452 sits mid-left, GSE162694 top-right, GSE135251 bottom-right
# matching 1:1 original Fig 1A topology and leaving top-left quadrant 100% clear for the legend box
if (mean(df$pc1_before[df$cohort == "GSE83452"]) > 0) {
  df$pc1_before <- -df$pc1_before
}

cent <- df %>%
  group_by(cohort) %>%
  summarise(cx = mean(pc1_before), cy = mean(pc2_before), n = n(), .groups = "drop")

df_seg <- left_join(df, cent, by = "cohort")
v1 <- round(df$var_pc1_before[1], 1)
v2 <- round(df$var_pc2_before[1], 1)

x_rng <- range(df$pc1_before); y_rng <- range(df$pc2_before)
x_span <- diff(x_rng); y_span <- diff(y_rng)

# Clean non-overlapping n= callouts matching original Fig 1A placement
cent_lab <- cent %>%
  mutate(lx = cx, ly = cy, lbl = paste0("n = ", n))
cent_lab$lx[cent_lab$cohort == "GSE83452"]  <- cent$cx[cent$cohort == "GSE83452"] + 0.04 * x_span
cent_lab$ly[cent_lab$cohort == "GSE83452"]  <- min(df$pc2_before[df$cohort == "GSE83452"]) - 0.13 * y_span
cent_lab$lx[cent_lab$cohort == "GSE162694"] <- cent$cx[cent$cohort == "GSE162694"] - 0.02 * x_span
cent_lab$ly[cent_lab$cohort == "GSE162694"] <- min(df$pc2_before[df$cohort == "GSE162694"]) - 0.11 * y_span
cent_lab$lx[cent_lab$cohort == "GSE135251"] <- cent$cx[cent$cohort == "GSE135251"] + 0.02 * x_span
cent_lab$ly[cent_lab$cohort == "GSE135251"] <- min(df$pc2_before[df$cohort == "GSE135251"]) - 0.10 * y_span

p <- ggplot(df_seg, aes(x = pc1_before, y = pc2_before, colour = cohort, shape = cohort)) +
  geom_hline(yintercept = 0, linetype = "dotted", colour = "#B85C5C", linewidth = 0.55) +
  geom_vline(xintercept = 0, linetype = "dotted", colour = "#B85C5C", linewidth = 0.55) +
  geom_segment(aes(x = cx, y = cy, xend = pc1_before, yend = pc2_before),
               linewidth = LWD_PCA_RAY, alpha = 0.72, show.legend = FALSE) +
  geom_point(size = PCA_PT_SIZE, stroke = 0.50, alpha = 0.90) +
  geom_text(
    data = cent_lab, aes(x = lx, y = ly, label = lbl, colour = cohort),
    inherit.aes = FALSE, fontface = "bold", size = 8.6 / ggplot2::.pt, show.legend = FALSE
  ) +
  scale_colour_manual(values = PAL_PCA_COHORT, name = NULL) +
  scale_shape_manual(values = SHAPE_PCA_COHORT, name = NULL) +
  scale_x_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.10, 0.12))) +
  scale_y_continuous(labels = fmt_num_axis(), expand = expansion(mult = c(0.14, 0.12))) +
  labs(
    title = "PCA before batch correction",
    x = sprintf("Comp 1: %.1f%% variance", v1),
    y = sprintf("Comp 2: %.1f%% variance", v2)
  ) +
  theme_sun_box() +
  theme(
    legend.position = c(0.24, 0.82),
    legend.background = element_rect(fill = alpha("white", 0.96), colour = INK_BLACK, linewidth = 0.45),
    legend.margin = margin(2, 4, 2, 4),
    legend.key.height = unit(9.5, "pt"),
    legend.key.width  = unit(10, "pt"),
    legend.text = element_text(size = 7.8, face = "bold"),
    plot.title = element_text(size = 10.6, hjust = 0.5)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_A.pdf"), 2.95, 2.85)
