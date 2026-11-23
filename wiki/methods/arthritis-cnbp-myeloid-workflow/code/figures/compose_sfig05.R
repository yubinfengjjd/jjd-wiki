#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Supplementary Figure 5 (Panels A–F):
# Functional Enrichment (Top5 BP), TNFSF14 Expression, Sphingolipid/Aging Scores,
# Bulk GSE93272 Validation & Native UpSetR::upset() 5-Cohort Risk Gene Intersections.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(stringr)
  library(gghalves)
  library(UpSetR)
  library(ggplotify)
  library(cowplot)
  library(scales)
  library(grid)
})

source("E:/research-wiki-env/sources/papers/pmc13169754/src/figures/_fig_common.R")
pal <- load_paper4_palette()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
s4_dir <- file.path(base_dir, "runs", "step04_aucell_gsea_roc")
s9_dir <- file.path(base_dir, "runs", "step09_bulk_clinical_glm")

gobp_df   <- read.csv(file.path(s4_dir, "pb_myeloid_gobp_top5.csv"), stringsAsFactors = FALSE)
pb_umap   <- read.csv(file.path(s2_dir, "pb_myeloid_umap.csv"), stringsAsFactors = FALSE)
pb_aucell <- read.csv(file.path(s4_dir, "pb_myeloid_aucell_scores.csv"), stringsAsFactors = FALSE)
g93272    <- read.csv(file.path(s9_dir, "bulk_GSE93272_scores.csv"), stringsAsFactors = FALSE)
upset_df  <- read.csv(file.path(s9_dir, "pb_cnbp_risk_genes_upset.csv"), stringsAsFactors = FALSE)

pb_st_levels <- names(pal$pb_myeloid_subtypes)
pb_st_cols   <- unlist(pal$pb_myeloid_subtypes)

# --- Hard Anti-Placeholder Assertions ---
assert_no_flat_violin(pb_aucell, "subtype", "Sphingolipid_metabolism", "SFig5C_Sphingolipid", min_nonzero_groups = 8L)
assert_no_flat_violin(pb_aucell, "subtype", "Aging_atlas", "SFig5D_Aging_Atlas", min_nonzero_groups = 8L)
assert_no_flat_violin(g93272, "group", "PB_CNBP_monocyte", "SFig5E_GSE93272", min_nonzero_groups = 2L)

# ==============================================================================
# Panel A: Top5 GO BP Horizontal Lollipop Faceted by PB Myeloid Subtype
# ==============================================================================
short_map <- c(
  "OAZ1+ monocyte" = "OAZ1+", "S100A10+ monocyte" = "S100A10+",
  "FCGR3A+ monocyte" = "FCGR3A+", "CNBP+ monocyte" = "CNBP+",
  "RNASEK+ monocyte" = "RNASEK+", "CXCR2+ monocyte" = "CXCR2+",
  "ALDH2+ dendritic cell" = "ALDH2+", "S100P+ monocyte" = "S100P+",
  "CCDC50+ monocyte" = "CCDC50+", "BANK1+ monocyte" = "BANK1+"
)

gobp_p <- gobp_df %>%
  filter(subtype %in% pb_st_levels, is.finite(p.adjust), p.adjust > 0) %>%
  mutate(
    neglog10p = -log10(pmax(p.adjust, 1e-300)),
    st_short = factor(short_map[subtype], levels = unname(short_map[pb_st_levels])),
    desc_clean = str_trunc(Description, width = 44, ellipsis = "..."),
    desc_uid = paste0(subtype, "___", desc_clean)
  ) %>%
  group_by(subtype) %>%
  arrange(neglog10p, .by_group = TRUE) %>%
  mutate(order_idx = row_number()) %>%
  ungroup()

gobp_p$desc_uid <- factor(gobp_p$desc_uid, levels = unique(gobp_p$desc_uid))
label_lookup <- setNames(gobp_p$desc_clean, as.character(gobp_p$desc_uid))

pA <- ggplot(gobp_p, aes(x = neglog10p, y = desc_uid)) +
  geom_segment(aes(x = 0, xend = neglog10p, y = desc_uid, yend = desc_uid), color = "#888888", linewidth = 0.42) +
  geom_point(aes(color = subtype), size = 2.15, alpha = 0.95) +
  scale_color_manual(values = pb_st_cols, guide = "none") +
  scale_y_discrete(labels = label_lookup) +
  scale_x_continuous(expand = expansion(mult = c(0.02, 0.12)), breaks = pretty_breaks(n = 4)) +
  facet_grid(st_short ~ ., scales = "free_y", space = "free_y") +
  labs(title = "Top5 BP", x = "-Log10(P.adjust)", y = NULL) +
  theme_paper4_pub(base_size = 7.2) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.45),
    axis.line = element_blank(),
    axis.text.y = element_text(size = 5.65, face = "bold", color = "black"),
    axis.text.x = element_text(size = 6.6, face = "bold"),
    axis.title.x = element_text(size = 7.4, face = "bold"),
    plot.title = element_text(size = 7.8, face = "bold", hjust = 0, margin = margin(b = 2)),
    strip.background = element_rect(fill = "#D9D9D9", color = "black", linewidth = 0.45),
    strip.text.y = element_text(size = 5.8, face = "bold", angle = 270, color = "black", margin = margin(2, 2, 2, 2)),
    panel.spacing.y = unit(0.10, "cm"),
    plot.margin = margin(4, 4, 4, 4)
  )

# ==============================================================================
# Panel B: TNFSF14 Feature UMAP on PB Myeloid (Grey Background + Viridis-R Overlay)
# ==============================================================================
pb_tnf <- pb_umap %>%
  inner_join(pb_aucell %>% dplyr::select(cell_id, TNFSF14), by = "cell_id")

tnf_zero <- filter(pb_tnf, TNFSF14 <= 0)
tnf_pos  <- filter(pb_tnf, TNFSF14 > 0) %>% arrange(TNFSF14)

pB_base <- ggplot() +
  geom_point(data = tnf_zero, aes(x = UMAP_1, y = UMAP_2), color = "#D8D8D8", size = 1.65, alpha = 0.85, stroke = 0) +
  geom_point(data = tnf_pos, aes(x = UMAP_1, y = UMAP_2, color = TNFSF14), size = 1.95, alpha = 0.95, stroke = 0) +
  scale_color_gradientn(
    colours = c("#FDE725", "#5EC962", "#21918C", "#3B528B", "#440154"),
    name = NULL
  ) +
  labs(title = "TNFSF14")

pB <- add_umap_l_axes(pB_base, pb_tnf$UMAP_1, pb_tnf$UMAP_2, frac = 0.25, text_size = 2.5, tight = TRUE) +
  theme(
    plot.title = element_text(size = 8.4, face = "bold", hjust = 0.5, margin = margin(b = 1)),
    legend.position = c(0.90, 0.28),
    legend.key.height = unit(0.65, "cm"),
    legend.key.width = unit(0.22, "cm"),
    legend.text = element_text(size = 6.5, face = "bold"),
    plot.margin = margin(2, 6, 2, 4)
  )

# ==============================================================================
# Panels C & D: Vertical Rainclouds (Sphingolipid metabolism & Aging atlas)
# ==============================================================================
make_pb_raincloud <- function(col_name, y_lab) {
  d <- pb_aucell %>%
    filter(subtype %in% pb_st_levels, is.finite(.data[[col_name]]))
  ord <- d %>%
    group_by(subtype) %>%
    summarise(med = median(.data[[col_name]], na.rm = TRUE), .groups = "drop") %>%
    arrange(desc(med)) %>%
    pull(subtype)
  d$subtype <- factor(d$subtype, levels = ord)
  kw_p <- stats::kruskal.test(d[[col_name]] ~ d$subtype)$p.value
  ymax_v <- max(d[[col_name]], na.rm = TRUE)
  ymin_v <- min(d[[col_name]], na.rm = TRUE)
  dy <- max(ymax_v - ymin_v, 0.01)

  ggplot(d, aes(x = subtype, y = .data[[col_name]], fill = subtype)) +
    gghalves::geom_half_violin(side = "r", alpha = 0.78, color = "#444444", linewidth = 0.30, width = 0.72, nudge = 0.06, trim = TRUE) +
    geom_boxplot(width = 0.22, outlier.shape = NA, color = "#222222", linewidth = 0.38, position = position_nudge(x = -0.10)) +
    scale_fill_manual(values = pb_st_cols, guide = "none") +
    annotate("text", x = 5.5, y = ymax_v + 0.06 * dy, label = fmt_p_pub(kw_p), size = 2.65, fontface = "bold") +
    scale_y_continuous(limits = c(ymin_v - 0.02 * dy, ymax_v + 0.14 * dy), breaks = pretty_breaks(n = 4)) +
    labs(title = "PB myeloid", x = NULL, y = y_lab) +
    theme_paper4_pub(base_size = 7.4) +
    theme(
      panel.border = element_rect(color = "black", fill = NA, linewidth = 0.50),
      axis.line = element_blank(),
      plot.title = element_text(size = 7.8, face = "bold", hjust = 0, margin = margin(b = 2)),
      axis.text.x = element_text(angle = 45, hjust = 1, size = 6.2, face = "bold"),
      axis.text.y = element_text(size = 6.6, face = "bold"),
      axis.title.y = element_text(size = 7.4, face = "bold"),
      plot.margin = margin(3, 5, 2, 4)
    )
}

pC <- make_pb_raincloud("Sphingolipid_metabolism", "Sphingolipid metabolism")
pD <- make_pb_raincloud("Aging_atlas", "Aging atlas")

# ==============================================================================
# Panel E: Bulk GSE93272 (Healthy vs RA, PB_CNBP_monocyte)
# ==============================================================================
g93272$group <- factor(g93272$group, levels = c("Healthy", "RA"))
pv_e <- suppressWarnings(wilcox.test(PB_CNBP_monocyte ~ group, data = g93272)$p.value)
ymax_e <- max(g93272$PB_CNBP_monocyte, na.rm = TRUE)
ymin_e <- min(g93272$PB_CNBP_monocyte, na.rm = TRUE)
dy_e <- max(ymax_e - ymin_e, 0.2)

set.seed(42)
pE <- ggplot(g93272, aes(x = group, y = PB_CNBP_monocyte, fill = group, color = group)) +
  geom_jitter(width = 0.26, size = 1.15, alpha = 0.65, stroke = 0.2) +
  geom_boxplot(width = 0.56, alpha = 0.35, color = "#222222", linewidth = 0.55, outlier.shape = NA) +
  scale_fill_manual(values = c("Healthy" = "#B9D4EA", "RA" = "#9CD4A3"), guide = "none") +
  scale_color_manual(values = c("Healthy" = "#6C9AC4", "RA" = "#58A667"), guide = "none") +
  annotate("segment", x = 1, xend = 2, y = ymax_e + 0.05 * dy_e, yend = ymax_e + 0.05 * dy_e, color = "black", linewidth = 0.45) +
  annotate("segment", x = 1, xend = 1, y = ymax_e + 0.02 * dy_e, yend = ymax_e + 0.05 * dy_e, color = "black", linewidth = 0.45) +
  annotate("segment", x = 2, xend = 2, y = ymax_e + 0.02 * dy_e, yend = ymax_e + 0.05 * dy_e, color = "black", linewidth = 0.45) +
  annotate("text", x = 1.5, y = ymax_e + 0.11 * dy_e, label = fmt_p_pub(pv_e), size = 2.65, fontface = "bold") +
  scale_y_continuous(limits = c(ymin_e - 0.04 * dy_e, ymax_e + 0.19 * dy_e), breaks = pretty_breaks(n = 5)) +
  labs(title = "GSE93272", x = NULL, y = "CNBP+ monocyte") +
  theme_paper4_pub(base_size = 7.8) +
  theme(
    panel.border = element_rect(color = "black", fill = NA, linewidth = 0.55),
    axis.line = element_blank(),
    plot.title = element_text(size = 8.0, face = "bold", hjust = 0, margin = margin(b = 2)),
    axis.text.x = element_text(size = 7.8, face = "bold"),
    axis.text.y = element_text(size = 7.0, face = "bold"),
    plot.margin = margin(4, 6, 4, 6)
  )

# ==============================================================================
# Panel F: Native UpSetR::upset() for 5-Cohort PB CNBP+ Risk Genes (222 real genes)
# ==============================================================================
upset_sets <- c("GSE93272_RA", "GSE25101_AS", "GSE15573_RA", "GSE117769_AS", "GSE117769_PsA")
upset_in <- upset_df %>% dplyr::select(all_of(upset_sets)) %>% mutate(across(everything(), as.integer))
set_bar_cols <- c("#8DC390", "#D98A8E", "#A7B084", "#A8B0D0", "#F3E19B")

upset_grob <- ggplotify::as.grob(function() {
  print(UpSetR::upset(
    upset_in,
    sets = upset_sets,
    keep.order = TRUE,
    order.by = "freq",
    mb.ratio = c(0.60, 0.40),
    main.bar.color = "#A9BCE0",
    sets.bar.color = set_bar_cols,
    matrix.color = "#6E85B2",
    shade.color = "#F3F5F8",
    point.size = 2.1,
    line.size = 0.72,
    mainbar.y.label = "Intersection Size",
    sets.x.label = "Set Size",
    text.scale = c(0.82, 0.74, 0.74, 0.68, 0.68, 0.70),
    number.angles = 20
  ))
})

pF <- ggdraw() +
  draw_grob(upset_grob, x = 0.01, y = 0.01, width = 0.98, height = 0.96) +
  theme(plot.background = element_rect(fill = "white", color = NA))

# ==============================================================================
# Compose Full Supp Figure 5 Matching Cropped Official Aspect Ratio
# ==============================================================================
orig_dims <- get_png_dims(file.path(base_dir, "intake", "figures_official", "SFig5.png"))
fig_w <- 15.0
fig_h <- fig_w / orig_dims$aspect
cat(sprintf("Official SFig5.png: %dx%d (AR=%.4f) -> Replica canvas: %.2f x %.2f in\n",
            orig_dims$width, orig_dims$height, orig_dims$aspect, fig_w, fig_h))

tag_panel <- function(p, letter, x = 0.010, y = 0.988) {
  ggdraw(p) + draw_label(letter, x = x, y = y, hjust = 0, vjust = 1, fontface = "bold", size = 11.5)
}

col_mid <- plot_grid(
  tag_panel(pB, "B"),
  tag_panel(pC, "C"),
  tag_panel(pD, "D"),
  ncol = 1, rel_heights = c(0.32, 0.34, 0.34)
)
col_right <- plot_grid(
  tag_panel(pE, "E"),
  tag_panel(pF, "F"),
  ncol = 1, rel_heights = c(0.44, 0.56)
)

sfig5_final <- plot_grid(
  tag_panel(pA, "A"),
  col_mid,
  col_right,
  nrow = 1, rel_widths = c(0.41, 0.30, 0.29)
) + theme(plot.background = element_rect(fill = "white", color = NA))

save_fig_dual(sfig5_final, file.path(base_dir, "review", "sfig05_replica"), width_in = fig_w, height_in = fig_h, dpi = 300)
