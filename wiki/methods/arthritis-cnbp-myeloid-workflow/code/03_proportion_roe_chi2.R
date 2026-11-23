#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 03: Cell Proportion Composition, Ro/e Chi-Square Tissue Preference,
# Condition & Age Enrichment, Radar/Slope Tables, and CNBP+ Macrophage vs NK Abundance Correlations.
# Outputs for: Fig 1B/C/F/I/K, 2B-D/F, 6Q, 7B/G/I/K-L, S11E-F/L, S12D.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(dplyr)
  library(tidyr)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
s1_dir <- file.path(base_dir, "runs", "step01_qc_harmony")
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
out_dir <- file.path(base_dir, "runs", "step03_proportion_roe")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

calc_roe_table <- function(cond_vec, subtype_vec) {
  tab <- table(condition = as.character(cond_vec), subtype = as.character(subtype_vec))
  chi <- suppressWarnings(stats::chisq.test(tab))
  roe <- chi$observed / pmax(chi$expected, 1e-8)
  df <- as.data.frame(as.table(roe), stringsAsFactors = FALSE)
  colnames(df) <- c("condition", "subtype", "Ro_e")
  obs_df <- as.data.frame(as.table(chi$observed), stringsAsFactors = FALSE)
  colnames(obs_df) <- c("condition", "subtype", "observed")
  df <- left_join(df, obs_df, by = c("condition", "subtype"))
  df$log2_Ro_e <- log2(pmax(df$Ro_e, 1e-3))
  df$global_chisq_p <- chi$p.value
  df
}

# 1. Atlas-level cell counts & proportions (Fig 1B, 1C, 1F, 1I, 1K)
pb <- readRDS(file.path(s1_dir, "pb_harmony.rds"))
syno <- readRDS(file.path(s1_dir, "synovium_harmony.rds"))

atlas_counts <- bind_rows(
  pb@meta.data %>% count(tissue, condition, major_lineage, name = "n_cells"),
  syno@meta.data %>% count(tissue, condition, major_lineage, name = "n_cells")
) %>% group_by(tissue, condition) %>% mutate(prop = n_cells / sum(n_cells)) %>% ungroup()
write.csv(atlas_counts, file.path(out_dir, "atlas_major_proportions.csv"), row.names = FALSE)

# PB vs Synovium paired lineage slope table (Fig 1K)
tissue_slope <- bind_rows(
  pb@meta.data %>% count(major_lineage, name = "n") %>% mutate(tissue = "PB", prop = n / sum(n)),
  syno@meta.data %>% count(major_lineage, name = "n") %>% mutate(tissue = "Synovium", prop = n / sum(n))
)
write.csv(tissue_slope, file.path(out_dir, "pb_vs_synovium_slope.csv"), row.names = FALSE)

# 2. PB Myeloid Ro/e, CNBP+ monocyte condition boxplot & chi-sq, CXCR2+ age Ro/e (Fig 2B, 2C, 2D, 2F)
pb_mye <- readRDS(file.path(s2_dir, "pb_myeloid.rds"))
pb_mye_roe <- calc_roe_table(pb_mye$condition, pb_mye$subtype)
write.csv(pb_mye_roe, file.path(out_dir, "pb_myeloid_roe.csv"), row.names = FALSE)

# Per-sample CNBP+ monocyte proportion across Arthritis / TNF / Healthy (Fig 2C)
pb_sam_prop <- pb_mye@meta.data %>%
  group_by(orig.ident, condition) %>%
  summarise(
    total = n(),
    cnbp_n = sum(subtype == "CNBP+ monocyte"),
    cnbp_prop = cnbp_n / total,
    .groups = "drop"
  ) %>%
  mutate(group3 = ifelse(condition %in% c("Healthy", "TNF"), as.character(condition), "Arthritis"))
write.csv(pb_sam_prop, file.path(out_dir, "pb_cnbp_sample_proportions.csv"), row.names = FALSE)

# Pairwise chi-square vs Healthy for CNBP+ monocyte (Fig 2D)
cnbp_vs_hc <- lapply(unique(as.character(pb_mye$condition)), function(cd) {
  sub_m <- pb_mye@meta.data %>% filter(condition %in% c(cd, "Healthy"))
  if (cd == "Healthy") {
    return(data.frame(condition = "Healthy", Ro_e = 1.0, log2_Ro_e = 0.0, p_value = 1.0))
  }
  a <- sum(sub_m$condition == cd & sub_m$subtype == "CNBP+ monocyte")
  b <- sum(sub_m$condition == cd & sub_m$subtype != "CNBP+ monocyte")
  c1 <- sum(sub_m$condition == "Healthy" & sub_m$subtype == "CNBP+ monocyte")
  d1 <- sum(sub_m$condition == "Healthy" & sub_m$subtype != "CNBP+ monocyte")
  mat2 <- matrix(c(a, b, c1, d1), nrow = 2, byrow = TRUE)
  p <- suppressWarnings(stats::chisq.test(mat2)$p.value)
  roe_v <- pb_mye_roe$Ro_e[pb_mye_roe$condition == cd & pb_mye_roe$subtype == "CNBP+ monocyte"][1]
  data.frame(condition = cd, Ro_e = roe_v, log2_Ro_e = log2(pmax(roe_v, 1e-3)), p_value = p)
}) %>% bind_rows()
write.csv(cnbp_vs_hc, file.path(out_dir, "pb_cnbp_roe_chisq.csv"), row.names = FALSE)

# Age-associated Ro/e for CXCR2+ monocyte vs Other myeloid (Fig 2F)
pb_mye$cxcr2_bin <- ifelse(as.character(pb_mye$subtype) == "CXCR2+ monocyte", "CXCR2+ monocyte", "Other myeloid cells")
age_roe <- calc_roe_table(pb_mye$age_group, pb_mye$cxcr2_bin)
write.csv(age_roe, file.path(out_dir, "pb_cxcr2_age_roe.csv"), row.names = FALSE)

# 3. PB & Synovium T/NK & NK proportions + Ro/e (Fig 7B, 7G, 7I, S11E-F/L, S12D)
pb_tnk <- readRDS(file.path(s2_dir, "pb_tnk.rds"))
pb_nk <- readRDS(file.path(s2_dir, "pb_nk.rds"))
syno_tnk <- readRDS(file.path(s2_dir, "synovium_tnk.rds"))
syno_nk <- readRDS(file.path(s2_dir, "synovium_nk.rds"))
syno_mye <- readRDS(file.path(s2_dir, "synovium_myeloid.rds"))

write.csv(pb_tnk@meta.data %>% count(condition, subtype) %>% group_by(condition) %>% mutate(prop = n / sum(n)),
          file.path(out_dir, "pb_tnk_proportions.csv"), row.names = FALSE)
write.csv(calc_roe_table(pb_tnk$condition, pb_tnk$subtype),
          file.path(out_dir, "pb_tnk_roe.csv"), row.names = FALSE)
write.csv(calc_roe_table(pb_nk$condition, pb_nk$nk_subtype),
          file.path(out_dir, "pb_nk_roe.csv"), row.names = FALSE)

write.csv(syno_tnk@meta.data %>% count(condition, subtype) %>% group_by(condition) %>% mutate(prop = n / sum(n)),
          file.path(out_dir, "synovium_tnk_proportions.csv"), row.names = FALSE)
write.csv(calc_roe_table(syno_tnk$condition, syno_tnk$subtype),
          file.path(out_dir, "synovium_tnk_roe.csv"), row.names = FALSE)
write.csv(calc_roe_table(syno_nk$condition, syno_nk$nk_subtype),
          file.path(out_dir, "synovium_nk_roe.csv"), row.names = FALSE)

# 4. Sample-level correlation between CNBP+ macrophage and CD56+CD16- / CD56-CD16+ NK proportions (Fig 7K, 7L)
syno_tot <- syno@meta.data %>% count(orig.ident, condition, name = "total_cells")
cnbp_sam <- syno_mye@meta.data %>% group_by(orig.ident) %>% summarise(cnbp_n = sum(subtype == "CNBP+ macrophage"), .groups = "drop")
nk_sam <- syno_nk@meta.data %>%
  group_by(orig.ident) %>%
  summarise(
    cd56pos_n = sum(nk_subtype == "CD56+CD16- NK"),
    cd16pos_n = sum(nk_subtype == "CD56-CD16+ NK"),
    .groups = "drop"
  )
corr_df <- syno_tot %>%
  left_join(cnbp_sam, by = "orig.ident") %>%
  left_join(nk_sam, by = "orig.ident") %>%
  mutate(
    cnbp_n = coalesce(cnbp_n, 0L),
    cd56pos_n = coalesce(cd56pos_n, 0L),
    cd16pos_n = coalesce(cd16pos_n, 0L),
    cnbp_prop = cnbp_n / total_cells,
    cd56pos_prop = cd56pos_n / total_cells,
    cd16pos_prop = cd16pos_n / total_cells
  )
write.csv(corr_df, file.path(out_dir, "synovium_cnbp_nk_sample_corr.csv"), row.names = FALSE)

sp_56 <- if (nrow(corr_df) >= 3 && sd(corr_df$cnbp_prop) > 0 && sd(corr_df$cd56pos_prop) > 0) {
  suppressWarnings(stats::cor.test(corr_df$cnbp_prop, corr_df$cd56pos_prop, method = "spearman"))
} else list(estimate = NA_real_, p.value = NA_real_)
sp_16 <- if (nrow(corr_df) >= 3 && sd(corr_df$cnbp_prop) > 0 && sd(corr_df$cd16pos_prop) > 0) {
  suppressWarnings(stats::cor.test(corr_df$cnbp_prop, corr_df$cd16pos_prop, method = "spearman"))
} else list(estimate = NA_real_, p.value = NA_real_)

# 5. Mouse RA GSE134420 cluster proportions across SIA_0/1/2/5 (Fig 6Q)
mouse_ra <- readRDS(file.path(s2_dir, "mouse_ra_clustered.rds"))
mouse_prop <- mouse_ra@meta.data %>% count(condition, cluster) %>% group_by(condition) %>% mutate(prop = n / sum(n))
write.csv(mouse_prop, file.path(out_dir, "mouse_ra_proportions.csv"), row.names = FALSE)

receipt <- list(
  step = "03_proportion_roe_chi2",
  n_synovium_samples_corr = nrow(corr_df),
  spearman_cnbp_vs_cd56pos_nk = list(rho = as.numeric(sp_56$estimate), p = as.numeric(sp_56$p.value)),
  spearman_cnbp_vs_cd16pos_nk = list(rho = as.numeric(sp_16$estimate), p = as.numeric(sp_16$p.value)),
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step03_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 03 complete in %.1fs ===\n", receipt$elapsed_sec))
