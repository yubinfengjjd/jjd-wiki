# ==============================================================================
# src/figures/run_prototype_calibration.R
# Plan A Stage 6: 5-Prototype Visual Calibration Sheet (Sun et al., IJBM 2025)
# Calibrates all 5 core recurring chart archetypes BEFORE Wave 1-4 mass production:
#   Proto 1: Density scatter + OLS fit + slim inside colorbar (Fig 2K)
#   Proto 2: Translucent violin + notched boxplot + top bracket (Fig 2E GSE48452)
#   Proto 3: ComplexHeatmap locked-aspect + centered top colorbar (Fig 1C consensus)
#   Proto 4: KM survival curve + aligned risk table (Fig 9 TCGA-LIHC pre-fit survfit)
#   Proto 5: Validation ROC + 95% CI ribbon & horizontal comparator bar (Fig 3D + 3G)
# ==============================================================================

args <- commandArgs(trailingOnly = FALSE)
file_arg <- grep("^--file=", args, value = TRUE)
script_dir <- if (length(file_arg) > 0) dirname(normalizePath(sub("^--file=", "", file_arg[1]), winslash = "/")) else getwd()
paper_root <- normalizePath(file.path(script_dir, "..", ".."), winslash = "/")
Sys.setenv(PAPER_ROOT = paper_root)

source(file.path(paper_root, "src", "theme_tokens.R"))
source(file.path(paper_root, "src", "primitives.R"))

out_dir <- file.path(paper_root, "runs", "prototype_calibration")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# ---- Proto 1: Density Scatter (Fig 2K frozen n=744) ----
df_2k <- read.delim(file.path(paper_root, "data_small", "fig02_mbds_ecm_scatter.tsv"), check.names = FALSE)
st_2k <- read.delim(file.path(paper_root, "data_small", "fig02_mbds_ecm_stats.tsv"), check.names = FALSE)
p1 <- prim_density_scatter(
  df = df_2k, x_col = "mbds_z", y_col = "ecm_assembly_z",
  r_val = st_2k$pearson_r[1], p_val = st_2k$p_value[1], n_val = st_2k$n_dedup[1],
  x_lab = "MBDS", y_lab = "ECM assembly"
) + labs(title = "Proto 1: Density Scatter (Fig 2K)")
save_panel_pdf_png(p1, file.path(out_dir, "proto1_density_scatter.pdf"), width_in = 3.2, height_in = 3.2)

# ---- Proto 2: Multi-Group Violin + Notched Boxplot (Fig 2D GSE167523, notch_safe=TRUE) ----
df_2c <- read.delim(file.path(paper_root, "data_small", "fig02_mbds_cohorts.tsv"), check.names = FALSE)
st_2c <- read.delim(file.path(paper_root, "data_small", "fig02_mbds_cohorts_stats.tsv"), check.names = FALSE)
sub_2d <- df_2c[df_2c$cohort == "GSE167523", , drop = FALSE]
p_2d   <- st_2c$p_value[st_2c$cohort == "GSE167523"][1]
p2 <- prim_violin_box_cohort(
  df = sub_2d, group_col = "group", val_col = "mbds_z",
  group_levels = c("NAFL", "NASH"),
  box_pal = PAL_DISEASE[c("NAFL", "NASH")], violin_pal = PAL_DISEASE_V[c("NAFL", "NASH")],
  star_label = p_to_star(p_2d, "ns"),
  cohort_label = "GSE167523",
  top_title = "Proto 2: Violin+Notched Box (Fig 2D)",
  notched = TRUE
)
save_panel_pdf_png(p2, file.path(out_dir, "proto2_violin_box.pdf"), width_in = 3.2, height_in = 3.2)

# ---- Proto 3: ComplexHeatmap Locked Cell Aspect + Centered Top Colorbar (Fig 1C) ----
obj_1c <- readRDS(file.path(paper_root, "data_small", "objects", "fig01_consensus_k2.rds"))
draw_p3 <- prim_consensus_heatmap(
  mat = obj_1c$consensusMatrix_k2,
  hclust_obj = obj_1c$consensusTree_k2,
  cluster_vec = obj_1c$clusters$cluster,
  width_mm = 50.0, height_mm = 50.0,
  bottom_title = "Proto 3: ComplexHeatmap (Fig 1C)",
  show_colorbar = TRUE,
  colorbar_title = "Consensus"
)
save_panel_pdf_png(NULL, file.path(out_dir, "proto3_complex_heatmap.pdf"), width_in = 3.2, height_in = 3.2, draw_fn = draw_p3)

# ---- Proto 4: KM Survival Curve + Aligned Risk Table (Fig 9 TCGA-LIHC pre-fit survfit) ----
suppressPackageStartupMessages({
  library(survival)
  library(patchwork)
})
sf_list <- readRDS(file.path(paper_root, "data_small", "objects", "fig09_survfit_list.rds"))
sf_tcga <- sf_list$primary$TCGA_LIHC$sf_locked
st_09   <- read.delim(file.path(paper_root, "data_small", "fig09_maxstat_cutpoints.tsv"), check.names = FALSE)
p_tcga  <- st_09$logrank_p_train_locked[st_09$track == "primary_leakage_free" & st_09$cohort == "TCGA-LIHC"][1]

# Build pure deterministic KM curve & risk-table directly from pre-fit survfit summary (zero re-fitting)
s_sum <- summary(sf_tcga)
km_df <- data.frame(
  time   = s_sum$time,
  surv   = s_sum$surv,
  strata = sub("^g_locked=", "", as.character(s_sum$strata)),
  stringsAsFactors = FALSE
)
# Add time=0 start rows
starts <- data.frame(time = 0, surv = 1, strata = unique(km_df$strata), stringsAsFactors = FALSE)
km_df <- rbind(starts, km_df)
km_df$strata <- factor(km_df$strata, levels = c("RS-low", "RS-high"))

t_breaks <- seq(0, 100, by = 20)
s_tab <- summary(sf_tcga, times = t_breaks, extend = TRUE)
rt_df <- data.frame(
  time   = s_tab$time,
  n_risk = s_tab$n.risk,
  strata = factor(sub("^g_locked=", "", as.character(s_tab$strata)), levels = c("RS-high", "RS-low"))
)

p4_top <- ggplot(km_df, aes(x = time, y = surv, colour = strata)) +
  geom_step(linewidth = 0.90) +
  scale_colour_manual(values = c("RS-low" = "#2967A4", "RS-high" = "#DB123C"), name = NULL) +
  annotate("text", x = 3, y = 0.14, label = fmt_p_display(p_tcga), hjust = 0,
           size = 8.8 / ggplot2::.pt, colour = INK_BLACK) +
  scale_x_continuous(breaks = t_breaks, expand = c(0.06, 0)) +
  coord_cartesian(xlim = c(-2, 105), ylim = c(0, 1.02)) +
  scale_y_continuous(breaks = seq(0, 1, 0.25), expand = c(0.01, 0)) +
  labs(title = "Proto 4: KM + Risk Table (Fig 9)", x = NULL, y = "Survival probability") +
  theme_sun_classic() +
  theme(
    legend.position = c(0.76, 0.84),
    plot.title = element_text(size = 10.2, hjust = 0.5),
    plot.margin = margin(4, 6, 2, 5)
  )

p4_bot <- ggplot(rt_df, aes(x = time, y = strata, label = n_risk, colour = strata)) +
  geom_text(size = 8.0 / ggplot2::.pt, fontface = "bold") +
  scale_colour_manual(values = c("RS-low" = "#2967A4", "RS-high" = "#DB123C"), guide = "none") +
  scale_x_continuous(breaks = t_breaks, expand = c(0.06, 0)) +
  coord_cartesian(xlim = c(-2, 105)) +
  labs(x = "Time (months)", y = NULL) +
  theme_sun_classic() +
  theme(
    axis.line.y = element_blank(),
    axis.ticks.y = element_blank(),
    axis.text.y = element_text(size = 8.2, face = "bold", colour = INK_BLACK, margin = margin(r = 4)),
    plot.margin = margin(0, 6, 4, 5)
  )

p4 <- p4_top / p4_bot + patchwork::plot_layout(heights = c(3.2, 1.0))
save_panel_pdf_png(p4, file.path(out_dir, "proto4_km_risktable.pdf"), width_in = 3.6, height_in = 3.2)

# ---- Proto 5: Empirical ROC + 95% CI Ribbon + Comparator Horizontal Bar (Fig 3D + 3G) ----
roc_all <- read.delim(file.path(paper_root, "data_small", "fig03_validation_roc_curves.tsv"), check.names = FALSE)
emp_all <- read.delim(file.path(paper_root, "data_small", "fig03_validation_empirical_roc.tsv"), check.names = FALSE)
auc_all <- read.delim(file.path(paper_root, "data_small", "fig03_validation_auc_summary.tsv"), check.names = FALSE)
cmp_all <- read.delim(file.path(paper_root, "data_small", "fig03_comparator_auc_forest.tsv"), check.names = FALSE)

sub_roc <- roc_all[roc_all$cohort == "GSE135251", , drop = FALSE]
sub_emp <- emp_all[emp_all$cohort == "GSE135251", , drop = FALSE]
sub_auc <- auc_all[auc_all$cohort == "GSE135251", , drop = FALSE]
sub_cmp <- cmp_all[cmp_all$cohort == "GSE135251", , drop = FALSE]

p5a <- prim_roc_ci_panel(sub_roc, sub_emp, sub_auc$auc[1], sub_auc$ci_low[1], sub_auc$ci_high[1],
                         title_txt = "Proto 5A: Empirical ROC+CI (Fig 3D)")
p5b <- prim_comparator_bar_ci(sub_cmp, title_txt = "Proto 5B: Comparator Bar (Fig 3G)")
p5  <- p5a | p5b
save_panel_pdf_png(p5, file.path(out_dir, "proto5_roc_comparator.pdf"), width_in = 6.4, height_in = 3.2)

cat("All 5 calibration prototypes rendered successfully.\n")
