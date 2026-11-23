#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 3:
# ROGUE Purity Resolution Sweep Across Integrated Atlases & GSE134420 +
# Per-Cluster ROGUE Boxplot for Integrated Synovial T/NK Cells (Native ROGUE Package).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(tibble)
  library(ROGUE)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")

rogue_sweep <- read.csv(file.path(s2_dir, "rogue_resolution_sweep.csv"), stringsAsFactors = FALSE)
tnk_rds <- readRDS(file.path(s2_dir, "synovium_tnk.rds"))

# --- Hard Anti-Placeholder Assertions on Sweep Curves ---
sweep_series <- split(rogue_sweep$n_below_0.9, rogue_sweep$atlas)
assert_series_distinct(sweep_series, "SFig3_ROGUE_Resolution_Sweeps")

# ==============================================================================
# Helper: Resolution Sweep Line + Open-Circle Plot (Official SFig3 Style)
# ==============================================================================
make_rogue_sweep_plot <- function(atlas_name, y_lab = NULL) {
  d <- rogue_sweep %>%
    filter(atlas == atlas_name) %>%
    arrange(resolution)
  ymax_v <- max(d$n_below_0.9, na.rm = TRUE)
  ymin_v <- min(0, min(d$n_below_0.9, na.rm = TRUE))

  ggplot(d, aes(x = resolution, y = n_below_0.9)) +
    geom_line(color = "#4C72B0", linewidth = 0.55) +
    geom_point(shape = 21, fill = "white", color = "#4C72B0", size = 2.2, stroke = 0.75) +
    scale_x_continuous(limits = c(0.0, 1.04), breaks = seq(0, 1.0, by = 0.2), labels = sprintf("%.1f", seq(0, 1.0, by = 0.2))) +
    scale_y_continuous(limits = c(ymin_v, max(ymax_v * 1.08, 1)), breaks = pretty_breaks(n = 4)) +
    labs(title = atlas_name, x = "resolution", y = y_lab) +
    theme_paper4_pub(base_size = 8.0) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.60),
      axis.line = element_blank(),
      plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 3)),
      axis.text = element_text(size = 7.4, face = "bold"),
      axis.title = element_text(size = 8.0, face = "bold"),
      plot.margin = margin(6, 8, 4, 6)
    )
}

p_r1_c1 <- make_rogue_sweep_plot("Integrated PB myeloid cells", "Dataset number (ROGUE<0.9)")
p_r1_c2 <- make_rogue_sweep_plot("Integrated synovial myeloid cells", NULL)
p_r1_c3 <- make_rogue_sweep_plot("Integrated PB T/NK cells", NULL)

# Row 2: E-MTAB-8322 & GSE243917 honest exclusion cards + real GSE134420 curve
p_r2_c1 <- make_exclusion_slot(
  header_label = "E-MTAB-8322",
  badge_text = "excluded_external_cohort",
  body_lines = c(
    "ArrayExpress E-MTAB-8322 cohort",
    "omitted under P1 local-data boundary.",
    "Not fabricated or substituted."
  ),
  header_fill = "#E4ECF7", header_col = "#1B2A4A", border_col = "#7D95B5", bg_fill = "#FAFBFD"
)

p_r2_c2 <- make_exclusion_slot(
  header_label = "GSE243917",
  badge_text = "excluded_external_cohort",
  body_lines = c(
    "External GEO cohort GSE243917",
    "omitted under P1 local-data boundary.",
    "Not fabricated or substituted."
  ),
  header_fill = "#E4ECF7", header_col = "#1B2A4A", border_col = "#7D95B5", bg_fill = "#FAFBFD"
)

p_r2_c3 <- make_rogue_sweep_plot("GSE134420", NULL)

# Add shared Row 2 y-axis label matching official SFig3
ylab_r2 <- ggdraw() + draw_label("Sample number (ROGUE<0.9)", angle = 90, fontface = "bold", size = 8.2)
row2_inner <- plot_grid(p_r2_c1, p_r2_c2, p_r2_c3, nrow = 1, rel_widths = c(1, 1, 1))
row2 <- plot_grid(ylab_r2, row2_inner, nrow = 1, rel_widths = c(0.025, 0.975))

# ==============================================================================
# Row 3 Col 1: Native ROGUE Per-Sample Purity Boxplot for Integrated Synovial T/NK Cells
# ==============================================================================
expr_tnk <- as.matrix(GetAssayData(tnk_rds, assay = "RNA", layer = "data"))
st_levels_tnk <- c("IL7R+ T", "PIK3R1+ T", "JUN+ T", "RGS10+ T", "NK", "IRF4+ T")
st_to_id <- setNames(as.character(0:5), st_levels_tnk)

# Compute exact native ROGUE::SE_fun + ROGUE::CalculateRogue per donor sample (n >= 4 cells)
# matching ROGUE::rogue() internal algorithm without dropping smaller donor-cluster strata
rogue_rows <- list()
idx <- 0L
for (st in st_levels_tnk) {
  for (sam in unique(as.character(tnk_rds$orig.ident))) {
    cells <- which(as.character(tnk_rds$subtype) == st & as.character(tnk_rds$orig.ident) == sam)
    if (length(cells) < 4L) next
    sub_mat <- expr_tnk[, cells, drop = FALSE]
    sub_mat <- sub_mat[rowSums(sub_mat > 0) > 0, , drop = FALSE]
    if (nrow(sub_mat) < 20L) next
    r_val <- tryCatch({
      se_df <- ROGUE::SE_fun(sub_mat, span = 0.6)
      ROGUE::CalculateRogue(se_df, platform = "UMI")
    }, error = function(e) NA_real_)
    if (is.finite(r_val)) {
      idx <- idx + 1L
      rogue_rows[[idx]] <- data.frame(
        cluster_id = st_to_id[[st]],
        subtype = st,
        sample = sam,
        ROGUE = as.numeric(r_val),
        stringsAsFactors = FALSE
      )
    }
  }
}
tnk_rogue_df <- bind_rows(rogue_rows) %>%
  mutate(cluster_id = factor(cluster_id, levels = as.character(0:5)))

cat(sprintf("Computed native ROGUE scores for Integrated synovial T/NK cells: %d sample-cluster pairs across %d clusters\n",
            nrow(tnk_rogue_df), length(unique(tnk_rogue_df$cluster_id))))
assert_no_flat_violin(tnk_rogue_df, "cluster_id", "ROGUE", "SFig3_Synovium_TNK_ROGUE", min_nonzero_groups = 5L)

ymin_r3 <- min(tnk_rogue_df$ROGUE, na.rm = TRUE)
ymax_r3 <- max(tnk_rogue_df$ROGUE, na.rm = TRUE)

set.seed(42)
p_r3_c1 <- ggplot(tnk_rogue_df, aes(x = cluster_id, y = ROGUE)) +
  geom_boxplot(width = 0.62, fill = "white", color = "#3B5998", linewidth = 0.65, outlier.shape = NA) +
  geom_jitter(width = 0.10, shape = 21, fill = "#9AB8DB", color = "#3B5998", size = 1.85, stroke = 0.55, alpha = 0.90) +
  scale_y_continuous(limits = c(max(0.75, ymin_r3 - 0.015), min(1.0, ymax_r3 + 0.015)), breaks = pretty_breaks(n = 4)) +
  labs(title = "Integrated synovial T/NK cells", x = "Clusters", y = "ROGUE") +
  theme_paper4_pub(base_size = 8.0) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.60),
    axis.line = element_blank(),
    plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 3)),
    axis.text = element_text(size = 7.6, face = "bold"),
    axis.title = element_text(size = 8.0, face = "bold"),
    plot.margin = margin(6, 8, 4, 14)
  )

# White blank spacer matching official SFig3 (never patchwork::plot_spacer)
p_blank <- ggplot() + theme_void() + theme(plot.background = element_rect(fill = "white", color = NA))

# ==============================================================================
# Compose Full Supp Figure 3 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig3.png"))
fig_w <- 14.5
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig3.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

row1 <- plot_grid(p_r1_c1, p_r1_c2, p_r1_c3, nrow = 1, rel_widths = c(1.04, 0.98, 0.98))
row3 <- plot_grid(p_r3_c1, p_blank, p_blank, nrow = 1, rel_widths = c(1.06, 0.97, 0.97))

sfig3_final <- plot_grid(row1, row2, row3, ncol = 1, rel_heights = c(0.32, 0.32, 0.36)) +
  theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig3_final, file.path(base_dir, "review", "sfig03_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
