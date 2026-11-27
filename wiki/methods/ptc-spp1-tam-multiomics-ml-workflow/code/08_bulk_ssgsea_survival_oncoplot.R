## ============================================================================
## pmc13788201 · Step 08 — Bulk ssGSEA abundance (Fig. 5A–F), survival + fixed-
## time logistic OR (Fig. 5G–J) and TCGA mutation/CancerSEA oncoplot (SFig. 6).
## npj Precis Oncol (2026) 10:452 — Methods "Validation in bulk RNA-seq data".
##
## STRICT ISOLATION CONTRACT (plan.md §2.2.4):
##   * The only place Meta-PTC GEO matrices are merged + quantile-normalized +
##     ComBat-corrected is THIS step (descriptive Fig. 5D–F replication).
##     Step 9 (ML) is strictly forbidden from touching these merged products.
##   * TCGA and GTEx keep an explicit `normal_source` column so Fig. 5A–B can
##     display both the combined Normal group and the source-stratified
##     (Normal_GTEx vs ANT_TCGA) sensitivity view.
##   * Survival cutoffs are reported for BOTH the paper's exploratory
##     same-cohort maxstat cutoff AND a frozen non-data-driven median cutoff;
##     every fixed-time logistic analysis EXCLUDES subjects right-censored
##     before the horizon.
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(GSVA)
  library(limma)
  library(sva)
  library(survival)
  library(survminer)
  library(logistf)
})

T0 <- Sys.time()
.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
PROJ <- .resolve_paper_root()
DS   <- file.path(PROJ, "data_small")
BULK <- file.path(DS, "bulk_clean")
FIG5 <- file.path(DS, "fig05")
RUNS <- file.path(PROJ, "runs")
dir.create(FIG5, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS, recursive = TRUE, showWarnings = FALSE)

DAYS_PER_MONTH <- 30.4375
HORIZON_MONTHS <- 60          ## fixed 5-year horizon for binary outcomes

msg <- function(...) message(sprintf(...), appendLF = TRUE)
write_tsv <- function(x, path)
  fwrite(as.data.frame(x), file = path, sep = "\t", quote = FALSE)

read_gene_table <- function(path) {
  d <- fread(path)
  gcol <- intersect(c("feature", "gene", "Gene", "symbol"), names(d))[1]
  if (is.na(gcol)) gcol <- names(d)[1]
  unique(as.character(d[[gcol]]))
}

read_expr_gz <- function(path) {
  d <- fread(path)
  m <- as.matrix(d[, -1])
  rownames(m) <- as.character(d[[1]])
  m
}

## BH-FDR helper -----------------------------------------------------------
bh_fdr <- function(p) p.adjust(p, method = "BH")

## ============================================================================
## 1. Load cohort reconciliation + clean matrices + marker gene sets
## ============================================================================
recon <- as.data.frame(fread(file.path(DS, "cohort_reconciliation.tsv")))
tcga_expr <- read_expr_gz(file.path(BULK, "tcga_expr_log2.tsv.gz"))
gtex_expr <- read_expr_gz(file.path(BULK, "gtex_thyroid_expr_log2.tsv.gz"))
clin <- as.data.frame(fread(file.path(BULK, "tcga_clinical_merged.tsv")))
msg("loaded: TCGA %d x %d | GTEx %d x %d | clinical %d rows",
    nrow(tcga_expr), ncol(tcga_expr), nrow(gtex_expr), ncol(gtex_expr),
    nrow(clin))

spp1_genes <- read_gene_table(file.path(DS, "markers_spp1_tam_top300.tsv"))
tm4_genes  <- read_gene_table(file.path(DS, "markers_tm4sf1_malig_top300.tsv"))
marker_sets <- list(
  SPP1_TAM     = spp1_genes,
  TM4SF1_Malig = tm4_genes
)
cancersea <- jsonlite::fromJSON(
  file.path(DS, "gene_sets", "cancersea_14states.json"))
stopifnot(length(cancersea) == 14L)

## sample subsets from the reconciliation table (single source of truth)
tcga_desc <- recon[recon$cohort_source == "TCGA-THCA_Xena_HiSeqV2" &
                     recon$in_step08_descriptive == TRUE, ]
gtex_rows <- recon[recon$tissue_type == "Normal_GTEx", ]
meta_desc <- recon[recon$in_step08_descriptive == TRUE &
                     startsWith(recon$cohort_source, "GSE"), ]

## ============================================================================
## 2. Fig. 5A–C — TCGA + GTEx ssGSEA (quantile-normalized on common genes)
## ============================================================================
## Cross-source comparability: TCGA (log2 norm_count+1) and GTEx (log2 TPM+1)
## are intersected on common gene symbols and quantile-normalized jointly —
## a descriptive harmonization for Fig. 5A–B only. `normal_source` keeps the
## Normal_GTEx vs ANT_TCGA provenance for source-stratified sensitivity.
tg_common <- intersect(rownames(tcga_expr), rownames(gtex_expr))
msg("TCGA-GTEx common genes: %d", length(tg_common))

tcga_desc_samples <- intersect(tcga_desc$sample_id, colnames(tcga_expr))
gtex_samples <- intersect(gtex_rows$sample_id, colnames(gtex_expr))
comb <- cbind(tcga_expr[tg_common, tcga_desc_samples, drop = FALSE],
              gtex_expr[tg_common, gtex_samples, drop = FALSE])
comb_norm <- normalizeBetweenArrays(comb, method = "quantile")

sets_tg <- lapply(marker_sets, function(g) intersect(g, tg_common))
msg("marker overlap (TCGA+GTEx): SPP1_TAM=%d TM4SF1_Malig=%d",
    length(sets_tg$SPP1_TAM), length(sets_tg$TM4SF1_Malig))
tg_scores <- GSVA::gsva(
  GSVA::ssgseaParam(exprData = comb_norm, geneSets = sets_tg),
  verbose = FALSE)

## per-sample abundance table with explicit source split
tg_annot <- rbind(
  data.frame(sample_id = tcga_desc_samples,
             cohort_source = "TCGA-THCA",
             normal_source = fifelse(
               tcga_desc$tissue_type[match(tcga_desc_samples,
                                           tcga_desc$sample_id)] == "ANT_TCGA",
               "ANT_TCGA", "Tumor_TCGA"),
             stringsAsFactors = FALSE),
  data.frame(sample_id = gtex_samples,
             cohort_source = "GTEx_v8",
             normal_source = "Normal_GTEx",
             stringsAsFactors = FALSE))
pn_map <- setNames(tcga_desc$harmonized_pN, tcga_desc$sample_id)
tg_annot$tissue_group <- ifelse(
  tg_annot$sample_id %in% names(pn_map),
  ifelse(pn_map[tg_annot$sample_id] == "Normal", "Normal",
         pn_map[tg_annot$sample_id]),
  "Normal")
tg_annot$SPP1_TAM <- as.numeric(tg_scores["SPP1_TAM", tg_annot$sample_id])
tg_annot$TM4SF1_Malig <- as.numeric(tg_scores["TM4SF1_Malig", tg_annot$sample_id])
write_tsv(tg_annot, file.path(FIG5, "fig05_tcga_gtex_abundance.tsv"))

## ============================================================================
## 3. TCGA-only ssGSEA (paired Tumor-ANT sensitivity + survival + SFig.6)
## ============================================================================
tcga_scores <- GSVA::gsva(
  GSVA::ssgseaParam(
    exprData = tcga_expr[intersect(tg_common, rownames(tcga_expr)), ],
    geneSets = sets_tg),
  verbose = FALSE)
cancersea_scores <- GSVA::gsva(
  GSVA::ssgseaParam(
    exprData = tcga_expr[intersect(tg_common, rownames(tcga_expr)), ],
    geneSets = lapply(cancersea, function(g) intersect(g, tg_common))),
  verbose = FALSE)

## paired Tumor(-01) vs ANT(-11) sensitivity on identical patient set
pair_rows <- recon[recon$tcga_paired_ant_patient == TRUE &
                     recon$tissue_type %in% c("Primary_Tumor", "ANT_TCGA"), ]
pair_tab <- merge(
  pair_rows[, c("sample_id", "patient_id", "tissue_type")],
  data.frame(sample_id = colnames(tcga_scores),
             SPP1_TAM = as.numeric(tcga_scores["SPP1_TAM", ]),
             TM4SF1_Malig = as.numeric(tcga_scores["TM4SF1_Malig", ])),
  by = "sample_id")
## keep only patients contributing BOTH a -01 tumor and a -11 ANT sample
tum_p <- pair_tab$patient_id[pair_tab$tissue_type == "Primary_Tumor"]
ant_p <- pair_tab$patient_id[pair_tab$tissue_type == "ANT_TCGA"]
paired_pats <- intersect(tum_p, ant_p)
pair_tab <- pair_tab[pair_tab$patient_id %in% paired_pats, ]
pw <- pair_tab[order(pair_tab$patient_id, pair_tab$tissue_type), ]
paired_stats <- do.call(rbind, lapply(c("SPP1_TAM", "TM4SF1_Malig"),
  function(v) {
    tum <- pw[pw$tissue_type == "Primary_Tumor", ]
    ant <- pw[pw$tissue_type == "ANT_TCGA", ]
    ant <- ant[match(tum$patient_id, ant$patient_id), ]
    w <- suppressWarnings(
      wilcox.test(tum[[v]], ant[[v]], paired = TRUE, exact = FALSE))
    data.frame(signature = v,
               n_paired_patients = nrow(tum),
               median_tumor = median(tum[[v]]),
               median_ant = median(ant[[v]]),
               wilcox_paired_p = w$p.value)
  }))
paired_stats$wilcox_paired_fdr <- bh_fdr(paired_stats$wilcox_paired_p)
write_tsv(pair_tab, file.path(FIG5, "step08_tcga_paired_samples.tsv"))
write_tsv(paired_stats, file.path(FIG5, "step08_tcga_paired_sensitivity.tsv"))
msg("paired Tumor-ANT sensitivity: %d patients", nrow(pair_tab) / 2)

## ============================================================================
## 4. Meta-PTC descriptive cohort — merge + quantile + ComBat (Step 8 ONLY)
## ============================================================================
gse_ids <- c("GSE29265", "GSE60542", "GSE33630", "GSE6004", "GSE35570")
gse_mats <- lapply(gse_ids, function(g)
  read_expr_gz(file.path(BULK, "meta_ptc_per_gse_raw",
                         sprintf("%s_expr_log2.tsv.gz", g))))
names(gse_mats) <- gse_ids
meta_common <- Reduce(intersect, lapply(gse_mats, rownames))
msg("Meta-PTC common genes across 5 GSEs: %d", length(meta_common))
meta_comb <- do.call(cbind, lapply(gse_ids, function(g)
  gse_mats[[g]][meta_common, , drop = FALSE]))
batch_id <- rep(gse_ids, times = as.integer(vapply(gse_mats, ncol, numeric(1))))
meta_norm <- normalizeBetweenArrays(meta_comb, method = "quantile")
meta_combat <- sva::ComBat(dat = meta_norm, batch = batch_id,
                           mod = NULL, par.prior = TRUE)
## ^ Step-8 descriptive-only product; Step 9 must NOT reuse it.
sets_meta <- lapply(marker_sets, function(g) intersect(g, meta_common))
meta_scores <- GSVA::gsva(
  GSVA::ssgseaParam(exprData = meta_combat, geneSets = sets_meta),
  verbose = FALSE)

meta_annot <- meta_desc[meta_desc$sample_id %in% colnames(meta_combat), ]
meta_annot$SPP1_TAM <- as.numeric(
  meta_scores["SPP1_TAM", meta_annot$sample_id])
meta_annot$TM4SF1_Malig <- as.numeric(
  meta_scores["TM4SF1_Malig", meta_annot$sample_id])
meta_annot$tissue_group <- ifelse(meta_annot$tissue_type == "Normal_GEO",
                                  "Normal",
                                  meta_annot$harmonized_pN)
write_tsv(meta_annot, file.path(FIG5, "fig05_meta_ptc_abundance.tsv"))

## ============================================================================
## 5. Pairwise Wilcoxon (BH-FDR) + Spearman — Fig. 5A–F stats
## ============================================================================
pairwise_wilcox <- function(df, value_col, group_col, family) {
  lv <- levels(factor(df[[group_col]]))
  cb <- combn(lv, 2, simplify = FALSE)
  out <- lapply(cb, function(p) {
    x <- df[[value_col]][df[[group_col]] == p[1]]
    y <- df[[value_col]][df[[group_col]] == p[2]]
    w <- suppressWarnings(wilcox.test(x, y, exact = FALSE))
    data.frame(family = family, signature = value_col,
               group_a = p[1], group_b = p[2],
               n_a = length(x), n_b = length(y),
               median_a = median(x), median_b = median(y),
               wilcox_p = w$p.value)
  })
  do.call(rbind, out)
}

stat_list <- list(
  pairwise_wilcox(tg_annot[tg_annot$tissue_group %in% c("Normal", "pN0", "pN1"), ],
                  "SPP1_TAM", "tissue_group", "fig05A_tcga_gtex"),
  pairwise_wilcox(tg_annot[tg_annot$tissue_group %in% c("Normal", "pN0", "pN1"), ],
                  "TM4SF1_Malig", "tissue_group", "fig05B_tcga_gtex"),
  ## source-stratified Normal sensitivity (Normal_GTEx vs ANT_TCGA)
  pairwise_wilcox(tg_annot[tg_annot$normal_source %in%
                             c("Normal_GTEx", "ANT_TCGA"), ],
                  "SPP1_TAM", "normal_source", "fig05_normal_source_split"),
  pairwise_wilcox(tg_annot[tg_annot$normal_source %in%
                             c("Normal_GTEx", "ANT_TCGA"), ],
                  "TM4SF1_Malig", "normal_source", "fig05_normal_source_split"),
  pairwise_wilcox(meta_annot[meta_annot$tissue_group %in%
                               c("Normal", "pN0", "pN1"), ],
                  "SPP1_TAM", "tissue_group", "fig05D_meta_ptc"),
  pairwise_wilcox(meta_annot[meta_annot$tissue_group %in%
                               c("Normal", "pN0", "pN1"), ],
                  "TM4SF1_Malig", "tissue_group", "fig05E_meta_ptc")
)
group_stats <- do.call(rbind, stat_list)
group_stats$wilcox_fdr <- bh_fdr(group_stats$wilcox_p)
group_stats$spearman_rho <- NA_real_
group_stats$spearman_p <- NA_real_

## Spearman SPP1_TAM ~ TM4SF1_Malig per cohort (Fig. 5C, 5F) + Fig. 5F comparable (excl. pNX/NA)
meta_comp <- meta_annot[meta_annot$tissue_group %in% c("Normal", "pN0", "pN1"), ]
sp_rows <- rbind(
  data.frame(family = "fig05C_spearman_tcga_gtex",
             signature = "SPP1_TAM~TM4SF1_Malig",
             group_a = "all", group_b = "spearman",
             n_a = nrow(tg_annot), n_b = NA_integer_,
             median_a = NA_real_, median_b = NA_real_,
             wilcox_p = NA_real_,
             spearman_rho = suppressWarnings(
               cor(tg_annot$SPP1_TAM, tg_annot$TM4SF1_Malig,
                   method = "spearman")),
             spearman_p = suppressWarnings(
               cor.test(tg_annot$SPP1_TAM, tg_annot$TM4SF1_Malig,
                        method = "spearman", exact = FALSE)$p.value),
             wilcox_fdr = NA_real_),
  data.frame(family = "fig05F_spearman_meta_ptc_all",
             signature = "SPP1_TAM~TM4SF1_Malig",
             group_a = "all_incl_pNX", group_b = "spearman",
             n_a = nrow(meta_annot), n_b = NA_integer_,
             median_a = NA_real_, median_b = NA_real_,
             wilcox_p = NA_real_,
             spearman_rho = suppressWarnings(
               cor(meta_annot$SPP1_TAM, meta_annot$TM4SF1_Malig,
                   method = "spearman")),
             spearman_p = suppressWarnings(
               cor.test(meta_annot$SPP1_TAM, meta_annot$TM4SF1_Malig,
                        method = "spearman", exact = FALSE)$p.value),
             wilcox_fdr = NA_real_),
  data.frame(family = "fig05F_spearman_meta_ptc_excl_pNX",
             signature = "SPP1_TAM~TM4SF1_Malig",
             group_a = "comparable_Normal_pN0_pN1_only", group_b = "spearman",
             n_a = nrow(meta_comp), n_b = NA_integer_,
             median_a = NA_real_, median_b = NA_real_,
             wilcox_p = NA_real_,
             spearman_rho = suppressWarnings(
               cor(meta_comp$SPP1_TAM, meta_comp$TM4SF1_Malig,
                   method = "spearman")),
             spearman_p = suppressWarnings(
               cor.test(meta_comp$SPP1_TAM, meta_comp$TM4SF1_Malig,
                        method = "spearman", exact = FALSE)$p.value),
             wilcox_fdr = NA_real_))
group_stats <- rbind(group_stats, sp_rows)
write_tsv(group_stats, file.path(FIG5, "fig05_group_stats_fdr.tsv"))

## Panel denominator reconciliation table alongside Fig. 5 outputs
denom_tab <- data.frame(
  panel = c("Fig5A-C_TCGA_GTEx", "Fig5D-E_MetaPTC_groups", "Fig5F_MetaPTC_all",
            "Fig5F_MetaPTC_comparable_excl_pNX", "Step08_TCGA_paired_ANT",
            "Fig5G-H_TCGA_survival", "Fig5I-J_TCGA_60mo_OS", "Fig5I-J_TCGA_60mo_PFI",
            "Step09_TCGA_ML_verified", "Step09_MetaPTC_ML_verified"),
  actual_n = c(nrow(tg_annot), nrow(meta_comp), nrow(meta_annot), nrow(meta_comp),
               nrow(pair_tab) / 2, sum(recon$in_step09_ml_classification == TRUE &
               recon$cohort_source == "TCGA-THCA_Xena_HiSeqV2"),
               NA_integer_, NA_integer_,
               sum(recon$in_step09_ml_classification == TRUE &
                   recon$cohort_source == "TCGA-THCA_Xena_HiSeqV2"),
               sum(recon$in_step09_ml_classification == TRUE &
                   startsWith(recon$cohort_source, "GSE"))),
  paper_claimed_n = c("786 (515+279=794 downloaded)", "191 (120 Normal+21 pN0+50 pN1)",
                      "191", "191", "65 ANT (unpaired in paper)", "450",
                      "450 (horizon unspecified)", "450 (horizon unspecified)",
                      "450 (Methods) / 500 (MOESM3)", "71 (MOESM3)"),
  composition_and_diff = c(
    sprintf("653 Normal_GTEx (v8) + 59 ANT_TCGA + 230 pN0 + 225 pN1 = %d (GTEx v8 has 653 vs Toil 279; Xena HiSeqV2 has 59 ANT + 455 verified pN0/pN1)", nrow(tg_annot)),
    sprintf("150 Normal_GEO + 14 pN0 + 19 pN1 = %d (pNX/NA excluded from group comparisons)", nrow(meta_comp)),
    sprintf("%d total incl. 148 pNX/NA primary PTC across 5 GEO series (GSE29265/60542/33630/6004/35570)", nrow(meta_annot)),
    sprintf("%d comparable subset (150 Normal + 14 pN0 + 19 pN1; sensitivity excluding 148 pNX/NA)", nrow(meta_comp)),
    sprintf("%d paired TCGA patients contributing both -01 primary tumor and -11 ANT", nrow(pair_tab) / 2),
    "455 verified pN0/pN1 primary tumors (454 with non-missing OS/PFI time; 50 pNX excluded)",
    "Fixed 60-month horizon excluding subjects right-censored before 60 months (see fig05_logistic_or_forest.tsv)",
    "Fixed 60-month horizon excluding subjects right-censored before 60 months (see fig05_logistic_or_forest.tsv)",
    "455 verified pN0/pN1 TCGA -01 patients (230 pN0 + 225 pN1; MOESM3 500 included 49 pNX/NA)",
    "33 verified primary PTC from GSE60542 (14 pN0 + 19 pN1; MOESM3 71 mixed 23 Normal + 17 LN metastases)"
  ),
  stringsAsFactors = FALSE
)

## ============================================================================
## 6. Fig. 5G–H — KM survival: exploratory maxstat + frozen median sensitivity
## ============================================================================
surv_df <- clin[clin$tissue_type == "Primary_Tumor" &
                  clin$harmonized_pN %in% c("pN0", "pN1"), ]
surv_df$SPP1_TAM <- as.numeric(
  tcga_scores["SPP1_TAM", surv_df$sample_id])
surv_df <- surv_df[!is.na(surv_df$SPP1_TAM), ]
for (ep in c("OS", "PFI")) {
  surv_df[[paste0(ep, "_months")]] <-
    surv_df[[paste0(ep, ".time")]] / DAYS_PER_MONTH
}

## exploratory same-cohort maxstat cutpoint (paper method, explicitly flagged)
cp <- tryCatch(
  survminer::surv_cutpoint(surv_df, time = "OS_months", event = "OS",
                           variables = "SPP1_TAM",
                           minprop = 0.1),
  error = function(e) NULL)
maxstat_cut <- if (!is.null(cp)) cp$cutpoint$cutpoint else NA_real_
median_cut <- median(surv_df$SPP1_TAM, na.rm = TRUE)
msg("SPP1_TAM cutoffs: maxstat(exploratory)=%.4f median(frozen)=%.4f",
    maxstat_cut, median_cut)

surv_df$group_exploratory <- ifelse(surv_df$SPP1_TAM >= maxstat_cut,
                                    "High", "Low")
surv_df$group_frozen_median <- ifelse(surv_df$SPP1_TAM >= median_cut,
                                      "High", "Low")

surv_export <- surv_df[, c("sample_id", "patient_id", "harmonized_pN",
                            "SPP1_TAM", "group_exploratory",
                            "group_frozen_median",
                            "OS", "OS.time", "OS_months",
                            "PFI", "PFI.time", "PFI_months",
                            "age", "sex", "pT", "pN", "pM", "pStage",
                            "BRAF_mut")]
write_tsv(surv_export, file.path(FIG5, "fig05_survival_data.tsv"))

km_stats <- list()
for (ep in c("OS", "PFI")) {
  time_col <- paste0(ep, "_months")
  for (pn in c("pN0", "pN1", "all")) {
    for (cm in c("exploratory_same_cohort_maxstat",
                 "same_cohort_outcome_blind_median_sensitivity")) {
      gcol <- ifelse(cm == "exploratory_same_cohort_maxstat",
                     "group_exploratory", "group_frozen_median")
      d <- surv_df[surv_df[[ep]] %in% c(0, 1) &
                     !is.na(surv_df[[time_col]]), ]
      if (pn != "all") d <- d[d$harmonized_pN == pn, ]
      d <- d[d[[gcol]] %in% c("High", "Low"), ]
      if (nrow(d) < 10 || length(unique(d[[gcol]])) < 2) next
      d$grp <- factor(d[[gcol]], levels = c("Low", "High"))
      ev_high <- sum(d[[ep]] == 1 & d$grp == "High", na.rm = TRUE)
      ev_low  <- sum(d[[ep]] == 1 & d$grp == "Low",  na.rm = TRUE)
      sdif <- tryCatch(survdiff(Surv(d[[time_col]], d[[ep]]) ~ d$grp),
                       error = function(e) NULL)
      lr_p <- if (!is.null(sdif))
        pchisq(sdif$chisq, 1, lower.tail = FALSE) else NA_real_
      cx <- tryCatch(
        suppressWarnings(coxph(Surv(d[[time_col]], d[[ep]]) ~ grp, data = d)),
        error = function(e) NULL)
      hr <- lo <- hi <- cox_p <- ph_p <- NA_real_
      cox_est <- FALSE; cox_note <- "fit_failed"
      if (!is.null(cx)) {
        s <- summary(cx)
        hr_raw <- s$conf.int[1, "exp(coef)"]
        lo_raw <- s$conf.int[1, "lower .95"]
        hi_raw <- s$conf.int[1, "upper .95"]
        cp_raw <- s$coefficients[1, "Pr(>|z|)"]
        sep_flag <- (ev_high == 0 || ev_low == 0 ||
                     !is.finite(hr_raw) || !is.finite(lo_raw) || !is.finite(hi_raw) ||
                     hr_raw > 1e4 || hr_raw < 1e-4 || hi_raw > 1e4)
        if (sep_flag) {
          cox_est <- FALSE
          cox_note <- sprintf("sparse_events_separation(events_high=%d,events_low=%d)", ev_high, ev_low)
        } else {
          hr <- hr_raw; lo <- lo_raw; hi <- hi_raw; cox_p <- cp_raw
          ph <- tryCatch(cox.zph(cx), error = function(e) NULL)
          ph_p <- if (!is.null(ph)) ph$table["grp", "p"] else NA_real_
          cox_est <- TRUE; cox_note <- "ok"
        }
      }
      ## multivariable Cox adjusted for age, sex, pStage (sensitivity)
      m_hr <- m_lo <- m_hi <- m_p <- NA_real_
      adj_est <- FALSE; adj_note <- "insufficient_n_or_not_fit"
      d2 <- d[!is.na(d$age) & !is.na(d$sex) & !is.na(d$pStage), ]
      if (nrow(d2) >= 20 && length(unique(d2$grp)) == 2) {
        cxm <- tryCatch(
          suppressWarnings(coxph(Surv(d2[[time_col]], d2[[ep]]) ~
                                   grp + age + sex + pStage, data = d2)),
          error = function(e) NULL)
        if (!is.null(cxm)) {
          s2 <- summary(cxm)
          mhr_r <- s2$conf.int["grpHigh", "exp(coef)"]
          mlo_r <- s2$conf.int["grpHigh", "lower .95"]
          mhi_r <- s2$conf.int["grpHigh", "upper .95"]
          mp_r  <- s2$coefficients["grpHigh", "Pr(>|z|)"]
          sep_m <- (ev_high == 0 || ev_low == 0 ||
                    !is.finite(mhr_r) || !is.finite(mlo_r) || !is.finite(mhi_r) ||
                    mhr_r > 1e4 || mhr_r < 1e-4 || mhi_r > 1e4)
          if (sep_m) {
            adj_est <- FALSE
            adj_note <- sprintf("sparse_events_separation(events=%d,covars=age+sex+pStage)", sum(d2[[ep]] == 1))
          } else {
            m_hr <- mhr_r; m_lo <- mlo_r; m_hi <- mhi_r; m_p <- mp_r
            adj_est <- TRUE; adj_note <- "ok"
          }
        }
      }
      km_stats[[length(km_stats) + 1]] <- data.frame(
        endpoint = ep, pn_stratum = pn, cutoff_mode = cm,
        cutoff_value = ifelse(cm == "exploratory_same_cohort_maxstat",
                              maxstat_cut, median_cut),
        n = nrow(d), events = sum(d[[ep]] == 1, na.rm = TRUE),
        events_high = ev_high, events_low = ev_low,
        n_high = sum(d$grp == "High"), n_low = sum(d$grp == "Low"),
        logrank_p = lr_p,
        cox_estimable = cox_est, cox_estimability_note = cox_note,
        cox_hr_high_vs_low = hr, hr_ci_low = lo, hr_ci_high = hi,
        cox_p = cox_p, cox_ph_p = ph_p,
        cox_adj_estimable = adj_est, cox_adj_estimability_note = adj_note,
        cox_adj_age_sex_pstage_hr = m_hr, cox_adj_ci_low = m_lo,
        cox_adj_ci_high = m_hi, cox_adj_p = m_p,
        stringsAsFactors = FALSE)
    }
  }
}
km_stats <- do.call(rbind, km_stats)
km_stats$logrank_fdr <- bh_fdr(km_stats$logrank_p)
km_stats$cox_fdr <- bh_fdr(km_stats$cox_p)
stopifnot(!any(is.infinite(as.matrix(km_stats[, vapply(km_stats, is.numeric, logical(1))]))))
write_tsv(km_stats, file.path(FIG5, "fig05_km_stats_sensitivity.tsv"))

## ============================================================================
## 7. Fig. 5I–J — fixed-time binary logistic OR (pre-horizon censored EXCLUDED)
## ============================================================================
mk_outcome <- function(d, event_col, time_col, horizon = NULL) {
  ## returns data.frame with .event (0/1); pre-horizon censored strictly removed:
  ##   * event = 1 if event occurred at or before horizon (ev == 1 & tm <= horizon)
  ##   * non-event = 0 if follow-up reached/exceeded horizon without event
  ##     (tm > horizon, OR right-censored exactly at tm == horizon with ev == 0)
  ##   * right-censored strictly before horizon (ev == 0 & tm < horizon): EXCLUDED
  ev <- d[[event_col]]
  tm <- d[[time_col]]
  keep <- !is.na(ev) & !is.na(tm) & ev %in% c(0, 1)
  d <- d[keep, ]; ev <- ev[keep]; tm <- tm[keep]
  if (!is.null(horizon)) {
    is_event <- ev == 1 & tm <= horizon
    is_nonev <- (tm > horizon) | (ev == 0 & tm == horizon)
    sel <- is_event | is_nonev
    d <- d[sel, ]
    d$.event <- as.integer(is_event[sel])
  } else {
    d$.event <- as.integer(ev)
  }
  d
}

logi_predictors <- function(d) {
  data.frame(
    SPP1_TAM_high_exploratory = d$group_exploratory == "High",
    SPP1_TAM_high_outcome_blind_median = d$group_frozen_median == "High",
    Diagnosis_age = as.numeric(d$age),
    Sex_male = d$sex == "Male" | d$sex == "MALE",
    pT2 = grepl("^T2", d$pT, ignore.case = TRUE),
    pT34 = grepl("^T3|^T4", d$pT, ignore.case = TRUE),
    pN1 = d$harmonized_pN == "pN1",
    pM1 = grepl("^M1", d$pM, ignore.case = TRUE),
    pStage_II = grepl("^Stage II(A|B|C)?$", d$pStage, ignore.case = TRUE),
    pStage_III_IV = grepl("^Stage (III|IV)", d$pStage, ignore.case = TRUE),
    BRAF_mut = d$BRAF_mut == TRUE | d$BRAF_mut == "TRUE",
    stringsAsFactors = FALSE)
}

or_rows <- list()
for (spec in list(
    list(name = "OS_at_60mo", ev = "OS", tm = "OS_months", hz = HORIZON_MONTHS),
    list(name = "PFI_at_60mo", ev = "PFI", tm = "PFI_months", hz = HORIZON_MONTHS),
    list(name = "OS_overall", ev = "OS", tm = "OS_months", hz = NULL),
    list(name = "PFI_overall", ev = "PFI", tm = "PFI_months", hz = NULL))) {
  d <- mk_outcome(surv_df, spec$ev, spec$tm, spec$hz)
  X <- logi_predictors(d)
  for (v in names(X)) {
    dd <- data.frame(y = d$.event, x = X[[v]])
    dd <- dd[!is.na(dd$x), ]
    if (nrow(dd) < 15 || length(unique(dd$y)) < 2) next
    if (is.logical(dd$x) && length(unique(dd$x)) < 2) next
    dd$x <- as.numeric(dd$x)
    g <- tryCatch(glm(y ~ x, data = dd, family = binomial()),
                  error = function(e) NULL)
    or_v <- lo_v <- hi_v <- p_v <- NA_real_
    if (!is.null(g)) {
      ci <- tryCatch(confint(g), error = function(e)
        suppressMessages(confint.default(g)))
      or_v <- exp(coef(g)["x"]); lo_v <- exp(ci["x", 1]); hi_v <- exp(ci["x", 2])
      p_v <- summary(g)$coefficients["x", "Pr(>|z|)"]
    }
    ## Firth penalized sensitivity for sparse events
    f <- tryCatch(logistf(y ~ x, data = dd), error = function(e) NULL)
    for_ <- flo <- fhi <- fp <- NA_real_
    if (!is.null(f)) {
      for_ <- exp(f$coefficients["x"]); flo <- exp(f$ci.lower["x"])
      fhi <- exp(f$ci.upper["x"]); fp <- f$prob["x"]
    }
    or_rows[[length(or_rows) + 1]] <- data.frame(
      outcome = spec$name, covariate = v,
      n = nrow(dd), events = sum(dd$y == 1),
      OR = or_v, CI_low = lo_v, CI_high = hi_v, p_value = p_v,
      firth_OR = for_, firth_CI_low = flo, firth_CI_high = fhi,
      firth_p = fp,
      horizon_months = ifelse(is.null(spec$hz), NA_real_, spec$hz),
      censored_before_horizon_excluded = !is.null(spec$hz))
  }
}
or_tab <- do.call(rbind, or_rows)
or_tab$p_fdr <- ave(or_tab$p_value, or_tab$outcome,
                    FUN = function(p) bh_fdr(p))
or_tab$firth_p_fdr <- ave(or_tab$firth_p, or_tab$outcome,
                         FUN = function(p) bh_fdr(p))
write_tsv(or_tab, file.path(FIG5, "fig05_logistic_or_forest.tsv"))
denom_tab$actual_n[denom_tab$panel == "Fig5I-J_TCGA_60mo_OS"] <-
  unique(or_tab$n[or_tab$outcome == "OS_at_60mo"])[1]
denom_tab$actual_n[denom_tab$panel == "Fig5I-J_TCGA_60mo_PFI"] <-
  unique(or_tab$n[or_tab$outcome == "PFI_at_60mo"])[1]
write_tsv(denom_tab, file.path(FIG5, "fig05_panel_denominators.tsv"))

## ============================================================================
## 8. SFig. 6 — TCGA mutation spectrum + CancerSEA ssGSEA + clinical tracks
## ============================================================================
muts <- jsonlite::fromJSON(
  file.path(PROJ, "data_raw", "tcga_gtex", "cbio_mutations.json"),
  simplifyDataFrame = TRUE)
muts$gene <- sub("[[:space:]].*$", "", ifelse(is.na(muts$keyword) | muts$keyword == "",
                                              "", muts$keyword))
muts <- muts[muts$gene != "", ]
## SFig.6 spans all primary-tumor patients with expression (pNX retained as
## an explicit track value, matching the paper's whole-cohort oncoplot)
tcga_patients <- unique(clin$patient_id[clin$tissue_type == "Primary_Tumor"])
muts <- muts[muts$patientId %in% tcga_patients, ]
gene_freq <- sort(table(muts$gene), decreasing = TRUE)
top_genes <- unique(c("BRAF", "NRAS", "HRAS", "KRAS",
                      names(head(gene_freq, 20))))

mut_long <- do.call(rbind, lapply(top_genes, function(g) {
  d <- muts[muts$gene == g, ]
  if (!nrow(d)) return(NULL)
  agg <- tapply(d$mutationType, d$patientId,
                function(x) if (length(x) > 1) "Multi_Hit" else x[1])
  data.frame(patient_id = names(agg), gene = g,
             variant_class = as.character(agg))
}))

sfig6 <- data.frame(patient_id = tcga_patients)
pt_rows <- clin[clin$tissue_type == "Primary_Tumor", ]
sfig6$sample_id <- pt_rows$sample_id[match(sfig6$patient_id,
                                          pt_rows$patient_id)]
sfig6 <- sfig6[!is.na(sfig6$sample_id), ]
sfig6$mutation_count <- sapply(sfig6$patient_id, function(p)
  sum(muts$patientId == p))
sfig6$BRAF <- sfig6$patient_id %in% muts$patientId[muts$gene == "BRAF"]
sfig6$NRAS <- sfig6$patient_id %in% muts$patientId[muts$gene == "NRAS"]
sfig6$HRAS <- sfig6$patient_id %in% muts$patientId[muts$gene == "HRAS"]
for (g in top_genes) {
  sub <- mut_long[mut_long$gene == g, ]
  sfig6[[paste0("mut_", g)]] <-
    sub$variant_class[match(sfig6$patient_id, sub$patient_id)]
  sfig6[[paste0("mut_", g)]][is.na(sfig6[[paste0("mut_", g)]])] <- "WT"
}
for (pw_name in names(cancersea))
  sfig6[[paste0("csea_", pw_name)]] <-
    as.numeric(cancersea_scores[pw_name, sfig6$sample_id])
sfig6$SPP1_TAM_score <- as.numeric(
  tcga_scores["SPP1_TAM", sfig6$sample_id])
cli <- clin[match(sfig6$sample_id, clin$sample_id), ]
sfig6$sex <- cli$sex; sfig6$age <- cli$age
sfig6$OS <- cli$OS; sfig6$DFS <- cli$DFI; sfig6$PFS <- cli$PFI
sfig6$pT <- cli$pT; sfig6$pN <- cli$pN; sfig6$pStage <- cli$pStage
sfig6$SPP1_TAM_group_median <- ifelse(
  sfig6$SPP1_TAM_score >= median(sfig6$SPP1_TAM_score, na.rm = TRUE),
  "High", "Low")
write_tsv(sfig6, file.path(FIG5, "sfig06_tcga_oncoplot_cancersea.tsv"))

## CancerSEA pathway Wilcoxon high vs low SPP1+ TAM + BH-FDR asterisks
pw_stats <- do.call(rbind, lapply(names(cancersea), function(p) {
  x <- sfig6[[paste0("csea_", p)]]
  hi <- x[sfig6$SPP1_TAM_group_median == "High"]
  lo <- x[sfig6$SPP1_TAM_group_median == "Low"]
  w <- suppressWarnings(wilcox.test(hi, lo, exact = FALSE))
  data.frame(pathway = p, n_high = length(hi), n_low = length(lo),
             median_high = median(hi), median_low = median(lo),
             wilcox_p = w$p.value)
}))
pw_stats$wilcox_fdr <- bh_fdr(pw_stats$wilcox_p)
pw_stats$asterisk <- ifelse(pw_stats$wilcox_fdr < 0.001, "***",
                     ifelse(pw_stats$wilcox_fdr < 0.01, "**",
                     ifelse(pw_stats$wilcox_fdr < 0.05, "*", "ns")))
write_tsv(pw_stats, file.path(FIG5, "sfig06_pathway_fdr.tsv"))

## ============================================================================
## 9. Receipt — FDR family registry + data audit
## ============================================================================
receipt <- list(
  step = "08_bulk_ssgsea_survival_oncoplot",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = 42L,
  gsva_api = "GSVA::ssgseaParam (GSVA >= 2.2.0)",
  isolation_contract = list(
    meta_ptc_combat = paste0(
      "normalizeBetweenArrays(quantile) + sva::ComBat(batch=gse_id, mod=NULL) ",
      "computed ONLY inside Step 8 for descriptive Fig. 5D-F; ",
      "Step 9 ML never reuses it."),
    survival_cutoffs = c("exploratory_same_cohort_maxstat",
                         "same_cohort_outcome_blind_median_sensitivity"),
    fixed_horizon_months = HORIZON_MONTHS,
    censored_before_horizon = "ev==0 & tm<60 strictly excluded; ev==0 & tm==60 completed 60-month follow-up without event; ev==1 & tm<=60 counted as event"
  ),
  cohort_n = list(
    tcga_descriptive = length(tcga_desc_samples),
    gtex_normal = length(gtex_samples),
    meta_ptc_descriptive = nrow(meta_annot),
    meta_by_group = as.list(table(meta_annot$tissue_group)),
    tcga_gtex_by_group = as.list(table(tg_annot$tissue_group)),
    paired_tumor_ant_patients = nrow(pair_tab) / 2,
    survival_evaluable = nrow(surv_df)
  ),
  gene_overlap = list(
    tcga_gtex_common_genes = length(tg_common),
    meta_ptc_common_genes = length(meta_common),
    spp1_tam_markers_loaded = length(spp1_genes),
    tm4sf1_markers_loaded = length(tm4_genes),
    spp1_tam_in_tg_common = length(sets_tg$SPP1_TAM),
    tm4sf1_in_tg_common = length(sets_tg$TM4SF1_Malig),
    spp1_tam_in_meta_common = length(sets_meta$SPP1_TAM),
    tm4sf1_in_meta_common = length(sets_meta$TM4SF1_Malig)
  ),
  fdr_registry = list(
    fig05_pairwise_wilcox = "BH-FDR over all Fig. 5A/B/D/E + normal-source comparisons",
    fig05_spearman = "per-cohort Spearman rho + asymptotic p (2 tests)",
    fig05_logrank_cox = "BH-FDR over endpoint x stratum x cutoff_mode table",
    fig05_logistic_or = "BH-FDR per outcome (OS_60m, PFI_60m, OS_overall, PFI_overall) across 11 covariates",
    sfig06_cancersea_wilcox = "BH-FDR over 14 CancerSEA pathways, high-vs-low SPP1+ TAM (frozen median)"
  ),
  leakage_note = paste0(
    "MOESM2/MOESM3 not touched; exploratory maxstat cutoff flagged as ",
    "same-cohort exploratory; frozen median cutoff provided as ",
    "non-data-driven sensitivity.")
)
write_json(receipt, file.path(RUNS, "step08_receipt.json"),
           auto_unbox = TRUE, pretty = TRUE)
msg("done -> %s", file.path(RUNS, "step08_receipt.json"))
