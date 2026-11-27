#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 6 Panel A (Iron Law 7 Pure Canvas · Full Native ComplexHeatmap)
# Native Packages: ComplexHeatmap::oncoPrint + ComplexHeatmap::Heatmap +
#                  ComplexHeatmap::HeatmapAnnotation (%v% strict 505-col alignment!)
# Vector plotmath superscripts (ZERO tofu, ZERO duplicate _1/_2 track suffixes!)
# Physical Size : 13.20 x 8.00 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

F5_DIR  <- file.path(DATA_DIR, "fig05")
onco_df <- data.table::fread(file.path(F5_DIR, "sfig06_tcga_oncoplot_cancersea.tsv"), data.table = FALSE)
sub_df  <- data.table::fread(file.path(F5_DIR, "sfig06_substitution_counts.tsv"), data.table = FALSE)
fdr_df  <- data.table::fread(file.path(F5_DIR, "sfig06_pathway_fdr.tsv"), data.table = FALSE)

stopifnot(
  nrow(onco_df) == 505L,
  nrow(sub_df) == 505L,
  nrow(fdr_df) == 14L,
  all(is.finite(onco_df$SPP1_TAM_score)),
  all(is.finite(onco_df$TM4SF1_Malig_score)),
  all(onco_df$patient_id %in% sub_df$patient_id)
)

onco_df <- onco_df %>%
  dplyr::arrange(SPP1_TAM_score, patient_id) %>%
  dplyr::left_join(
    sub_df %>% dplyr::select(patient_id, prop_Indels_other, prop_Transition, prop_Transversion),
    by = "patient_id"
  )
stopifnot(nrow(onco_df) == 505L, !any(is.na(onco_df$prop_Transition)))
n_samp <- nrow(onco_df)

# 1. Top Substitution stacked proportion matrix (505 x 3)
sub_mat <- as.matrix(onco_df[, c("prop_Indels_other", "prop_Transition", "prop_Transversion")])
colnames(sub_mat) <- c("Indels/other", "Transition", "Transversion")
PAL_SUB <- c("Indels/other" = "#E6B84C", "Transition" = "#5D8AA8", "Transversion" = "#D88A8A")

ha_top_sub <- ComplexHeatmap::HeatmapAnnotation(
  Substitution = ComplexHeatmap::anno_barplot(
    sub_mat,
    gp = grid::gpar(fill = unname(PAL_SUB), col = NA),
    bar_width = 1.0,
    border = TRUE,
    ylim = c(0, 1.05),
    axis_param = list(at = c(0, 0.5, 1), labels = c("0", "0.5", "1"), gp = grid::gpar(fontsize = 6.5, col = "#111111")),
    height = grid::unit(14.5, "mm")
  ),
  annotation_name_side = "right",
  annotation_name_gp   = grid::gpar(fontsize = 8.4, fontface = "bold", col = "#111111"),
  show_legend          = FALSE
)

# 2. Native ComplexHeatmap::oncoPrint Top-10 mutated genes
mut_cols  <- grep("^mut_", colnames(onco_df), value = TRUE)
gene_freq <- sapply(mut_cols, function(mc) sum(!is.na(onco_df[[mc]]) & onco_df[[mc]] != "WT" & onco_df[[mc]] != ""))
top10_cols  <- names(sort(gene_freq, decreasing = TRUE))[1:10]
top10_genes <- sub("^mut_", "", top10_cols)

gene_p <- sapply(top10_cols, function(mc) {
  m_bin <- (!is.na(onco_df[[mc]]) & onco_df[[mc]] != "WT" & onco_df[[mc]] != "")
  tbl <- table(m_bin, onco_df$SPP1_TAM_group_median)
  if (nrow(tbl) < 2L || ncol(tbl) < 2L) return(1)
  stats::fisher.test(tbl)$p.value
})
gene_star <- ifelse(gene_p < 0.001, "***", ifelse(gene_p < 0.01, "**", ifelse(gene_p < 0.05, "*", "")))

clean_alt <- function(v) {
  dplyr::case_when(
    is.na(v) | v == "" | v == "WT" ~ "",
    grepl("Missense", v, ignore.case = TRUE) ~ "Missense Mutation",
    grepl("Nonsense", v, ignore.case = TRUE) ~ "Nonsense Mutation",
    grepl("Splice", v, ignore.case = TRUE) ~ "Splice Site",
    grepl("Frame_Shift_Del", v, ignore.case = TRUE) ~ "Frame Shift Del",
    grepl("Frame_Shift_Ins", v, ignore.case = TRUE) ~ "Frame Shift Ins",
    grepl("In_Frame", v, ignore.case = TRUE) ~ "In Frame Del",
    grepl("Multi", v, ignore.case = TRUE) ~ "Multi Hit",
    TRUE ~ "Other"
  )
}

onco_mat <- do.call(rbind, lapply(top10_cols, function(mc) clean_alt(onco_df[[mc]])))
rownames(onco_mat) <- paste0(top10_genes, gene_star)
colnames(onco_mat) <- onco_df$patient_id

PAL_ALT <- c(
  "Missense Mutation" = "#3A5F82",
  "Splice Site"       = "#E5A468",
  "Nonsense Mutation" = "#C63B2B",
  "Frame Shift Del"   = "#8C6BB1",
  "Frame Shift Ins"   = "#409079",
  "In Frame Del"      = "#D97A6D",
  "Multi Hit"         = "#222222",
  "Other"             = "#7F8C8D"
)

alter_fun <- list(
  background = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.90, gp = grid::gpar(fill = "#F3F5F7", col = NA)),
  "Missense Mutation" = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Missense Mutation"], col = NA)),
  "Splice Site"       = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Splice Site"], col = NA)),
  "Nonsense Mutation" = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Nonsense Mutation"], col = NA)),
  "Frame Shift Del"   = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Frame Shift Del"], col = NA)),
  "Frame Shift Ins"   = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Frame Shift Ins"], col = NA)),
  "In Frame Del"      = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["In Frame Del"], col = NA)),
  "Multi Hit"         = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Multi Hit"], col = NA)),
  "Other"             = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Other"], col = NA))
)

ht_onco <- ComplexHeatmap::oncoPrint(
  onco_mat,
  name             = "onco_hm",
  alter_fun        = alter_fun,
  col              = PAL_ALT,
  row_order        = seq_len(nrow(onco_mat)),
  column_order     = seq_len(n_samp),
  remove_empty_columns = FALSE,
  remove_empty_rows    = FALSE,
  show_column_names    = FALSE,
  pct_side         = "left",
  pct_gp           = grid::gpar(fontsize = 7.4, col = "#111111"),
  row_names_side   = "right",
  row_names_gp     = grid::gpar(fontsize = 7.6, fontface = "bold.italic", col = "#111111"),
  top_annotation   = ha_top_sub,
  right_annotation = ComplexHeatmap::rowAnnotation(
    rbar = ComplexHeatmap::anno_oncoprint_barplot(
      axis_param = list(side = "top", at = c(0, 100, 200), labels = c("0", "100", "200"),
                        gp = grid::gpar(fontsize = 6.2, col = "#111111")),
      border = FALSE,
      width  = grid::unit(14, "mm")
    )
  ),
  height           = grid::unit(34, "mm"),
  border           = "#333333",
  show_heatmap_legend = FALSE
)

# 3. 14 CancerSEA ssGSEA Pathways Heatmap (Full Uncapped Standardized Z-score)
csea_cols <- paste0("csea_", fdr_df$pathway)
csea_mat  <- t(scale(as.matrix(onco_df[, csea_cols, drop = FALSE])))
rownames(csea_mat) <- paste0(fdr_df$pathway, " ", fdr_df$asterisk)
colnames(csea_mat) <- onco_df$patient_id
assert_matrix_nonconstant(csea_mat, "sfig06_cancersea_14x505")

z6_min <- min(csea_mat, na.rm = TRUE)
z6_max <- max(csea_mat, na.rm = TRUE)
z6_lim <- max(4.2, ceiling(max(abs(c(z6_min, z6_max))) * 10) / 10)

col_ssgsea <- circlize::colorRamp2(
  c(-z6_lim, -1.6, 0, 1.6, z6_lim),
  c("#23543A", "#68A07E", "#F3EED9", "#E5BD68", "#A86214")
)

# 4. 4 Aligned Continuous Scatter + Real LOESS Trend Tracks (Age, Mut Count, SPP1+ TAM, TM4SF1+ Malig)
# Note: ComplexHeatmap::anno_points() ignores smooth=TRUE, so real stats::loess(..., span=0.75)
#       polylines are overlaid cleanly in native coordinates via decorate_annotation() after draw()!
mut_cap <- pmin(onco_df$mutation_count, 60)
x_idx   <- seq_len(n_samp)

fit_age  <- stats::predict(stats::loess(onco_df$age ~ x_idx, span = 0.75))
fit_mut  <- stats::predict(stats::loess(onco_df$mutation_count ~ x_idx, span = 0.75)) # raw uncapped!
fit_spp1 <- stats::predict(stats::loess(onco_df$SPP1_TAM_score ~ x_idx, span = 0.75))
fit_tm4  <- stats::predict(stats::loess(onco_df$TM4SF1_Malig_score ~ x_idx, span = 0.75))

YLIM_AGE  <- c(10, 95)
YLIM_MUT  <- c(0, 65)
YLIM_SPP1 <- c(0.66, 1.60)
YLIM_TM4  <- c(0.76, 1.76)

ha_cont <- ComplexHeatmap::HeatmapAnnotation(
  diag_age = ComplexHeatmap::anno_points(
    onco_df$age,
    pch = 16, size = grid::unit(0.80, "mm"),
    gp = grid::gpar(col = "#333333"),
    ylim = YLIM_AGE,
    axis_param = list(at = c(20, 50, 80), gp = grid::gpar(fontsize = 6.2, col = "#111111")),
    border = TRUE, height = grid::unit(9.5, "mm")
  ),
  mut_cnt = ComplexHeatmap::anno_points(
    mut_cap,
    pch = 16, size = grid::unit(0.80, "mm"),
    gp = grid::gpar(col = "#333333"),
    ylim = YLIM_MUT,
    axis_param = list(at = c(0, 30, 60), gp = grid::gpar(fontsize = 6.2, col = "#111111")),
    border = TRUE, height = grid::unit(9.5, "mm")
  ),
  spp1_cont = ComplexHeatmap::anno_points(
    onco_df$SPP1_TAM_score,
    pch = 16, size = grid::unit(0.80, "mm"),
    gp = grid::gpar(col = "#333333"),
    ylim = YLIM_SPP1,
    axis_param = list(at = c(0.8, 1.1, 1.4), gp = grid::gpar(fontsize = 6.2, col = "#111111")),
    border = TRUE, height = grid::unit(9.5, "mm")
  ),
  tm4_cont = ComplexHeatmap::anno_points(
    onco_df$TM4SF1_Malig_score,
    pch = 16, size = grid::unit(0.80, "mm"),
    gp = grid::gpar(col = "#333333"),
    ylim = YLIM_TM4,
    axis_param = list(at = c(0.9, 1.3, 1.7), gp = grid::gpar(fontsize = 6.2, col = "#111111")),
    border = TRUE, height = grid::unit(9.5, "mm")
  ),
  annotation_label     = c("Diagnosis Age", "Mutation Count", "SPP1+ TAM", "TM4SF1+ Malig"),
  annotation_name_side = "right",
  annotation_name_gp   = grid::gpar(fontsize = 7.8, fontface = "bold", col = "#111111"),
  gap                  = grid::unit(1.2, "mm")
)

# 5. Bottom 9 Clinical & Stratification Ribbons (distinct internal name spp1_grp + vector plotmath label!)
clin_df <- onco_df %>%
  dplyr::mutate(
    Sex     = ifelse(is.na(sex) | sex == "", "NA", ifelse(toupper(sex) == "MALE", "Male", "Female")),
    pT_g    = dplyr::case_when(grepl("^T1", pT) ~ "T1", grepl("^T2", pT) ~ "T2",
                               grepl("^T3", pT) ~ "T3", grepl("^T4", pT) ~ "T4", TRUE ~ "TX"),
    pN_g    = dplyr::case_when(grepl("^N0", pN) ~ "N0", grepl("^N1", pN) ~ "N1", TRUE ~ "NX"),
    pM_g    = dplyr::case_when(pM == "M0" ~ "M0", pM == "M1" ~ "M1", TRUE ~ "MX"),
    Stage_g = dplyr::case_when(grepl("Stage IV", pStage) ~ "Stage IV", grepl("Stage III", pStage) ~ "Stage III",
                               grepl("Stage II", pStage) ~ "Stage II", grepl("Stage I", pStage) ~ "Stage I", TRUE ~ "NA"),
    OS_g    = ifelse(is.na(OS), "NA", ifelse(OS == 1, "Deceased", "Living")),
    DFS_g   = ifelse(is.na(DFS), "NA", ifelse(DFS == 1, "Recurred", "Disease Free")),
    PFS_g   = ifelse(is.na(PFS), "NA", ifelse(PFS == 1, "Progressed", "Progression Free")),
    SPP1_g  = SPP1_TAM_group_median
  )

PAL_CLIN <- list(
  Sex      = c("Female" = "#E8B4BC", "Male" = "#7DA7C4", "NA" = "#E5E5E5"),
  pT       = c("T1" = "#C5E1A5", "T2" = "#81C784", "T3" = "#FFB74D", "T4" = "#E57373", "TX" = "#E0E0E0"),
  pN       = c("N0" = "#90CAF9", "N1" = "#E57373", "NX" = "#E0E0E0"),
  pM       = c("M0" = "#A5D6A7", "M1" = "#C63B2B", "MX" = "#CFD8DC"),
  pStage   = c("Stage I" = "#C5E1A5", "Stage II" = "#81C784", "Stage III" = "#FFB74D", "Stage IV" = "#C63B2B", "NA" = "#E5E5E5"),
  os_stat  = c("Living" = "#86BDC8", "Deceased" = "#C63B2B", "NA" = "#E5E5E5"),
  dfs_stat = c("Disease Free" = "#A8CF87", "Recurred" = "#E5854B", "NA" = "#E5E5E5"),
  pfs_stat = c("Progression Free" = "#92B9DA", "Progressed" = "#D65A5A", "NA" = "#E5E5E5"),
  spp1_grp = c("Low" = "#38759F", "High" = "#C63B2B")
)

ha_clin <- ComplexHeatmap::HeatmapAnnotation(
  Sex      = clin_df$Sex,
  pT       = clin_df$pT_g,
  pN       = clin_df$pN_g,
  pM       = clin_df$pM_g,
  pStage   = clin_df$Stage_g,
  os_stat  = clin_df$OS_g,
  dfs_stat = clin_df$DFS_g,
  pfs_stat = clin_df$PFS_g,
  spp1_grp = clin_df$SPP1_g,
  col      = PAL_CLIN,
  simple_anno_size = grid::unit(3.3, "mm"),
  gap              = grid::unit(0.55, "mm"),
  border           = FALSE,
  show_legend      = FALSE,
  annotation_label     = c("Sex", "pT", "pN", "pM", "pStage", "OS Status", "DFS Status", "PFS Status", "SPP1+ TAM"),
  annotation_name_side = "right",
  annotation_name_gp   = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111")
)

ht_csea_full <- ComplexHeatmap::Heatmap(
  csea_mat,
  name              = "csea_hm",
  col               = col_ssgsea,
  cluster_rows      = FALSE,
  cluster_columns   = FALSE,
  show_column_names = FALSE,
  row_names_side    = "right",
  row_names_gp      = grid::gpar(fontsize = 7.6, col = "#111111"),
  bottom_annotation = c(ha_cont, ha_clin, gap = grid::unit(1.8, "mm")),
  height            = grid::unit(54, "mm"),
  border            = "#333333",
  use_raster        = FALSE,
  show_heatmap_legend = FALSE
)

ht_list <- ht_onco %v% ht_csea_full

# 6. Compact 2-column right-side legends matching ORIG SFig 6 (vector superscript SPP1+ TAM!)
mk_lgd <- function(title, named_cols, drop_na = TRUE) {
  if (drop_na) named_cols <- named_cols[names(named_cols) != "NA"]
  ComplexHeatmap::Legend(
    title       = title,
    at          = names(named_cols),
    legend_gp   = grid::gpar(fill = unname(named_cols), col = "#444444", lwd = 0.35),
    title_gp    = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111"),
    labels_gp   = grid::gpar(fontsize = 7.0, col = "#111111"),
    grid_height = grid::unit(2.8, "mm"),
    grid_width  = grid::unit(2.8, "mm"),
    row_gap     = grid::unit(0.5, "mm")
  )
}

lgd_ssgsea <- ComplexHeatmap::Legend(
  title         = "ssGSEA score",
  col_fun       = col_ssgsea,
  at            = c(-4, -2, 0, 2, 4),
  labels        = c("\u22124", "\u22122", "0", "2", "4"),
  title_gp      = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111"),
  labels_gp     = grid::gpar(fontsize = 7.0, col = "#111111"),
  legend_height = grid::unit(20, "mm"),
  grid_width    = grid::unit(3.2, "mm")
)

col1_lgd <- ComplexHeatmap::packLegend(
  mk_lgd("Alterations", PAL_ALT[names(PAL_ALT) != "Other"], drop_na = FALSE),
  mk_lgd("Substitution", PAL_SUB, drop_na = FALSE),
  mk_lgd("Sex", PAL_CLIN$Sex),
  mk_lgd("pT", PAL_CLIN$pT),
  mk_lgd("pN", PAL_CLIN$pN),
  mk_lgd("pM", PAL_CLIN$pM),
  direction = "vertical", gap = grid::unit(3.2, "mm")
)

col2_lgd <- ComplexHeatmap::packLegend(
  lgd_ssgsea,
  mk_lgd("pStage", PAL_CLIN$pStage),
  mk_lgd("OS Status", PAL_CLIN$os_stat),
  mk_lgd("DFS Status", PAL_CLIN$dfs_stat),
  mk_lgd("PFS Status", PAL_CLIN$pfs_stat),
  mk_lgd("SPP1+ TAM", PAL_CLIN$spp1_grp, drop_na = FALSE),
  mk_lgd("Missing", c("NA" = "#E5E5E5"), drop_na = FALSE),
  direction = "vertical", gap = grid::unit(2.6, "mm")
)

packed_right <- ComplexHeatmap::packLegend(col1_lgd, col2_lgd, direction = "horizontal", gap = grid::unit(4.5, "mm"))

draw_sfig06_A <- function() {
  grid::grid.newpage()
  ComplexHeatmap::draw(
    ht_list,
    ht_gap                 = grid::unit(1.8, "mm"),
    annotation_legend_list = list(packed_right),
    annotation_legend_side = "right",
    padding                = grid::unit(c(3.0, 3.0, 4.0, 3.0), "mm"),
    newpage                = FALSE
  )
  # Overlay genuine 505-column stats::loess(span = 0.75) vector trend lines in exact native coordinates!
  overlay_loess <- function(anno_name, y_fit, ylims) {
    ComplexHeatmap::decorate_annotation(anno_name, {
      y_clamped <- pmin(pmax(y_fit, ylims[1]), ylims[2])
      grid::grid.lines(
        x  = grid::unit(x_idx, "native"),
        y  = grid::unit(y_clamped, "native"),
        gp = grid::gpar(col = "#111111", lwd = 1.65)
      )
    })
  }
  overlay_loess("diag_age",  fit_age,  YLIM_AGE)
  overlay_loess("mut_cnt",   fit_mut,  YLIM_MUT)
  overlay_loess("spp1_cont", fit_spp1, YLIM_SPP1)
  overlay_loess("tm4_cont",  fit_tm4,  YLIM_TM4)
}

export_panel_draw(draw_sfig06_A, "sfig06", "A", width_in = 13.20, height_in = 8.00, dpi = 300L)
rm(list = ls()); gc()
