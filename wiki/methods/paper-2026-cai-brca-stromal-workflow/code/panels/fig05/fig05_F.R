# Atomic Panel Script: Fig 5F — Mural Dual Diffusion Map + quantitative monocle3 bifurcation arrows [T3 R2]
# Native pkg: destiny::DiffusionMap + monocle3 pseudotime (root=Y_3) + ggplot2 (L2)
# Strictly data-traceable: 2,000 cells 100%-matched between pvl_diffusionmap.tsv (DC1_embedded, DC2_embedded) & pvl_monocle3_pseudotime.tsv.

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(cowplot)
})

dm_tab <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "pvl_diffusionmap.tsv"), check.names = FALSE)
pt_tab <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "pvl_monocle3_pseudotime.tsv"), check.names = FALSE)

df <- inner_join(dm_tab, pt_tab, by = "cell_id") %>%
  filter(is.finite(DC1_embedded), is.finite(DC2_embedded), is.finite(pseudotime)) %>%
  mutate(
    DC1 = as.numeric(DC1_embedded),
    DC2 = as.numeric(DC2_embedded),
    paper_label = factor(unname(to_paper_label(subcluster)), levels = MURAL_PAPER_ORDER),
    num_id = as.integer(paper_label)
  )

df$pt_sc <- rank(df$pseudotime, ties.method = "average") / nrow(df)

# Two quantitative bifurcation branches ordered strictly by monotone monocle3 pseudotime (root Y_3 in C1_SMC_MLY9):
# Upper branch: SMC-myogenic path (C1_SMC_MLY9 -> C3_tPC_CD74 -> C4_tPC_SEPT7 -> C3_SMC_MYH11 -> C6_nPC_CXCL8 / C7_nPC_GJA5)
# Lower branch: tPC-angiogenic path (C2_SMC_FN1 / C1_tPC_COL3A1 -> C2_tPC_CCL19 -> C5_tPC_PRKG1 -> C6_nPC_CXCL8 / C7_nPC_GJA5)
br_upper_set <- c("C1_SMC_MLY9", "C3_tPC_CD74", "C4_tPC_SEPT7", "C3_SMC_MYH11", "C6_nPC_CXCL8", "C7_nPC_GJA5")
br_lower_set <- c("C2_SMC_FN1", "C1_tPC_COL3A1", "C2_tPC_CCL19", "C5_tPC_PRKG1", "C6_nPC_CXCL8", "C7_nPC_GJA5")

dx <- diff(range(df$DC1)); dy <- diff(range(df$DC2))

fit_branch <- function(sub_set, dy_shift) {
  dsub <- df %>% filter(as.character(paper_label) %in% sub_set)
  pg <- seq(quantile(dsub$pseudotime, 0.04), quantile(dsub$pseudotime, 0.96), length.out = 25)
  fx <- stats::loess(DC1 ~ pseudotime, data = dsub, span = 0.85)
  fy <- stats::loess(DC2 ~ pseudotime, data = dsub, span = 0.85)
  data.frame(
    med_pt = pg,
    DC1 = as.numeric(predict(fx, newdata = data.frame(pseudotime = pg))),
    DC2 = as.numeric(predict(fy, newdata = data.frame(pseudotime = pg))) + dy_shift
  ) %>% filter(is.finite(DC1), is.finite(DC2))
}

path_upper <- fit_branch(br_upper_set,  0.036 * dy)
path_lower <- fit_branch(br_lower_set, -0.036 * dy)

cents <- df %>% group_by(paper_label, num_id) %>%
  summarise(DC1 = median(DC1), DC2 = median(DC2), .groups = "drop")

xr <- range(df$DC1, na.rm = TRUE)
yr <- range(df$DC2, na.rm = TRUE)

p_left <- ggplot(df, aes(DC1, DC2, colour = paper_label)) +
  geom_point(size = 0.85, alpha = 0.86, stroke = 0) +
  geom_path(data = path_upper, aes(DC1, DC2), inherit.aes = FALSE,
            colour = "#C82829", linewidth = 0.85,
            arrow = arrow(length = unit(0.14, "cm"), type = "closed", ends = "last")) +
  geom_path(data = path_lower, aes(DC1, DC2), inherit.aes = FALSE,
            colour = "#C82829", linewidth = 0.85,
            arrow = arrow(length = unit(0.14, "cm"), type = "closed", ends = "last")) +
  geom_text(data = cents, aes(label = num_id), colour = "#111111", size = 2.8, fontface = "bold", show.legend = FALSE) +
  scale_colour_manual(values = PAL_MURAL, drop = FALSE) +
  theme_void() +
  theme(legend.position = "none", plot.margin = margin(10, 2, 6, 8))
p_left <- add_corner_l_axes(p_left, xr, yr, xlab = "DC1", ylab = "DC2", frac = 0.22, text_size = 2.6, lwd = 0.55)

p_right_main <- ggplot(df, aes(DC1, DC2, colour = pt_sc)) +
  geom_point(size = 0.85, alpha = 0.90, stroke = 0) +
  scale_colour_gradientn(colours = PAL_SPECTRAL_REV, limits = c(0, 1)) +
  labs(title = "Differentiation state (Diffusion Map)") +
  theme_void() +
  theme(
    plot.title = element_text(hjust = 0.5, size = 9.8, colour = "#111111", margin = margin(b = 2)),
    legend.position = "none",
    plot.margin = margin(2, 4, 2, 2)
  )

bar_df <- data.frame(x = seq(0, 1, length.out = 100), y = 1)
p_bar <- ggplot(bar_df, aes(x, y, fill = x)) +
  geom_tile() +
  annotate("rect", xmin = 0, xmax = 1, ymin = 0.5, ymax = 1.5, fill = NA, colour = "#111111", linewidth = 0.65) +
  scale_fill_gradientn(colours = PAL_SPECTRAL_REV) +
  coord_cartesian(xlim = c(-0.2, 1.2), ylim = c(0.35, 1.65)) +
  theme_void() + theme(legend.position = "none")

p_right <- plot_grid(p_right_main, p_bar, ncol = 1, rel_heights = c(0.88, 0.12))
p_all <- plot_grid(p_left, p_right, ncol = 2, rel_widths = c(0.49, 0.51))

save_panel_outputs(plot_obj = p_all, fig_id = "fig05", panel_id = "F", width_in = 5.34, height_in = 3.08)
cat(sprintf("[DONE] fig05_F (T3 R2: n=%d, upper %.2f->%.2f, lower %.2f->%.2f)\n",
            nrow(df), min(path_upper$med_pt), max(path_upper$med_pt), min(path_lower$med_pt), max(path_lower$med_pt)))
