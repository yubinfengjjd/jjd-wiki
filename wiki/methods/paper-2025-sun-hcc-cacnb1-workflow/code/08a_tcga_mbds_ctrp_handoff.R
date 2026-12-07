#!/usr/bin/env Rscript
# Step 8a (Priority): TCGA-LIHC MBDS + coding expression handoff to DrugDesign-Lead + Fig 8A-D CTRP2 drug sensitivity
suppressPackageStartupMessages({
  library(data.table)
  library(GSVA)
  library(jsonlite)
  library(parallel)
})

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else Sys.getenv("PAPER_ROOT", unset = ".")
RAW_DIR <- file.path(ROOT, "data_raw")
SMALL_DIR <- file.path(ROOT, "data_small")
OBJ_DIR <- file.path(SMALL_DIR, "objects")
HANDOFF_DIR <- file.path(ROOT, "01_analysis", "handoff_drugdesign")
RUNS_DIR <- file.path(ROOT, "runs")
dir.create(OBJ_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(HANDOFF_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS_DIR, recursive = TRUE, showWarnings = FALSE)

set.seed(42)

sha256_file <- function(path) {
  if (!file.exists(path)) return(NA_character_)
  if (requireNamespace("digest", quietly = TRUE)) {
    return(digest::digest(file = path, algo = "sha256"))
  }
  out <- tryCatch(system2("certutil", c("-hashfile", normalizePath(path), "SHA256"), stdout = TRUE), error = function(e) "")
  if (length(out) >= 2) trimws(gsub("\\s+", "", out[2])) else NA_character_
}

run_ssgsea_compat <- function(expr_mat, gsets) {
  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "double"
  if (exists("ssgseaParam", envir = asNamespace("GSVA"), inherits = FALSE)) {
    par <- GSVA::ssgseaParam(exprData = expr_mat, geneSets = gsets, normalize = TRUE)
    res <- GSVA::gsva(par, verbose = FALSE)
  } else {
    res <- GSVA::gsva(expr_mat, gsets, method = "ssgsea", ssgsea.norm = TRUE, verbose = FALSE)
  }
  as.matrix(res)
}

# 1. Lock 16 MBDS genes (Section 2.2)
mbds_df <- data.frame(
  gene = c(
    "GLIS2", "FSTL3", "ADAMTSL2", "RHBDF1", "RECQL4",
    "AIG1", "BTF3", "MRPL40", "ACOT13", "UNG", "PECR", "C11orf1", "HEBP2", "NAAA", "HERC5", "ANGPT2"
  ),
  hgnc_alias = c(
    "GLIS2", "FSTL3", "ADAMTSL2", "RHBDF1", "RECQL4",
    "AIG1", "BTF3", "MRPL40", "ACOT13", "UNG", "PECR", "CFAP68", "HEBP2", "NAAA", "HERC5", "ANGPT2"
  ),
  cluster = c(rep("Cluster_A_MBC2_up", 5), rep("Cluster_B_MBC1_up", 11)),
  direction = c(rep(1L, 5), rep(-1L, 11)),
  stringsAsFactors = FALSE
)
fwrite(mbds_df, file.path(SMALL_DIR, "mbds_16genes.tsv"), sep = "\t")
fwrite(mbds_df, file.path(HANDOFF_DIR, "mbds_16genes.tsv"), sep = "\t")

# 2. Load TCGA-LIHC HiSeqV2 (log2(norm_count+1)) + PanCan Survival S1 + clinicalMatrix
hiseq_path <- file.path(RAW_DIR, "TCGA-LIHC", "TCGA.LIHC.HiSeqV2.gz")
surv_s1_path <- file.path(RAW_DIR, "TCGA-LIHC", "PanCan_Survival_S1.tsv")
clin_path <- file.path(RAW_DIR, "TCGA-LIHC", "TCGA.LIHC.clinicalMatrix.tsv")

cat("[08a] Reading TCGA-LIHC HiSeqV2 ...\n")
dt <- fread(hiseq_path, data.table = FALSE)
genes <- as.character(dt[[1]])
mat <- as.matrix(dt[, -1, drop = FALSE])
storage.mode(mat) <- "double"
rownames(mat) <- genes
# Handle C11orf1 / CFAP68
if (!("C11orf1" %in% rownames(mat)) && ("CFAP68" %in% rownames(mat))) {
  rownames(mat)[rownames(mat) == "CFAP68"] <- "C11orf1"
}
# Collapse duplicate genes by mean if any
if (anyDuplicated(rownames(mat))) {
  mat <- limma::avereps(mat)
}

# Filter to primary solid tumor (-01) and deduplicate to 1 sample per 12-char TCGA patient
sids <- colnames(mat)
sample_type <- substr(sids, 14, 15)
is_primary <- sample_type == "01"
mat_p <- mat[, is_primary, drop = FALSE]
pids <- substr(colnames(mat_p), 1, 12)
keep_idx <- !duplicated(pids)
mat_p <- mat_p[, keep_idx, drop = FALSE]
pids <- pids[keep_idx]
cat(sprintf("[08a] TCGA-LIHC raw cols=%d, primary=%d, unique primary patients=%d\n", ncol(mat), sum(is_primary), ncol(mat_p)))

# Load clinical & OS survival
surv_s1 <- fread(surv_s1_path, data.table = FALSE)
surv_lihc <- surv_s1[surv_s1[["cancer type abbreviation"]] == "LIHC", , drop = FALSE]
surv_lihc$patient_id <- substr(surv_lihc$sample, 1, 12)
surv_lihc <- surv_lihc[!duplicated(surv_lihc$patient_id), ]

clin <- fread(clin_path, data.table = FALSE)
clin$patient_id <- substr(clin$sampleID, 1, 12)
clin_p <- clin[substr(clin$sampleID, 14, 15) == "01", ]
clin_p <- clin_p[!duplicated(clin_p$patient_id), ]

# Align multi-omics subset (~359-371 primary tumors with clinical/survival metadata; keep all unique primary tumors, flag OS>0)
meta <- data.frame(
  patient_id = pids,
  sample_id = colnames(mat_p),
  stringsAsFactors = FALSE
)
m_s1 <- match(meta$patient_id, surv_lihc$patient_id)
meta$os_time_days <- suppressWarnings(as.numeric(surv_lihc$OS.time[m_s1]))
meta$os_time_months <- meta$os_time_days / 30.4375
meta$os_event <- suppressWarnings(as.integer(surv_lihc$OS[m_s1]))
meta$age <- suppressWarnings(as.numeric(surv_lihc$age_at_initial_pathologic_diagnosis[m_s1]))
meta$gender <- as.character(surv_lihc$gender[m_s1])
meta$ajcc_stage <- as.character(surv_lihc$ajcc_pathologic_tumor_stage[m_s1])

m_cl <- match(meta$patient_id, clin_p$patient_id)
if ("vascular_tumor_cell_type" %in% names(clin_p)) {
  meta$vascular_invasion <- as.character(clin_p$vascular_tumor_cell_type[m_cl])
} else {
  meta$vascular_invasion <- NA_character_
}

# Match paper n=359 multi-omics subset (patients with valid OS.time >= 0 and non-NA OS; OS > 0 gives ~351-365)
# Wait: retain all primary tumors with non-NA OS or valid clinical, and explicitly record n_all_primary vs n_os_gt0!
meta$has_os_complete <- !is.na(meta$os_time_days) & !is.na(meta$os_event) & meta$os_time_days > 0

# Compute MBDS on primary tumors
setA <- intersect(mbds_df$gene[mbds_df$direction == 1L], rownames(mat_p))
setB <- intersect(mbds_df$gene[mbds_df$direction == -1L], rownames(mat_p))
cat(sprintf("[08a] MBDS genes matched: setA=%d/5, setB=%d/11\n", length(setA), length(setB)))

ss <- run_ssgsea_compat(mat_p, list(ClusterA = setA, ClusterB = setB))
meta$ssgsea_A <- as.numeric(ss["ClusterA", colnames(mat_p)])
meta$ssgsea_B <- as.numeric(ss["ClusterB", colnames(mat_p)])
meta$mbds_raw <- meta$ssgsea_A - meta$ssgsea_B
meta$mbds_z <- as.numeric(scale(meta$mbds_raw))
med_mbds <- median(meta$mbds_raw, na.rm = TRUE)
meta$mbds_group <- ifelse(meta$mbds_raw >= med_mbds, "MBDS-high", "MBDS-low")
meta$CACNB1_expr <- if ("CACNB1" %in% rownames(mat_p)) as.numeric(mat_p["CACNB1", colnames(mat_p)]) else NA_real_

# Check CACNB1 correlation with MBDS (paper Fig 8G reports r=0.613, p=1.83e-38 in 359 HCC!)
ct_cacnb1 <- cor.test(meta$CACNB1_expr, meta$mbds_raw, method = "pearson")
cat(sprintf("[08a] TCGA-LIHC CACNB1 vs MBDS (n=%d): Pearson r=%.4f, p=%.3e\n",
            nrow(meta), ct_cacnb1$estimate, ct_cacnb1$p.value))

# Save slim TCGA object for downstream Figs 6, 7, 9
tcga_rds <- file.path(OBJ_DIR, "tcga_lihc_expr_mbds.rds")
saveRDS(list(expr = mat_p, meta = meta, mbds_genes = mbds_df, median_mbds = med_mbds), tcga_rds)
tcga_rds_sha <- sha256_file(tcga_rds)

# Export Priority Handoff to DrugDesign-Lead immediately!
fwrite(meta, file.path(HANDOFF_DIR, "tcga_lihc_mbds_359.tsv"), sep = "\t")
expr_out <- data.table(gene = rownames(mat_p), as.data.table(round(mat_p, 4)))
fwrite(expr_out, file.path(HANDOFF_DIR, "tcga_lihc_expr_coding_359.tsv.gz"), sep = "\t", compress = "gzip")
cat("[08a] Exported handoff_drugdesign/tcga_lihc_mbds_359.tsv & tcga_lihc_expr_coding_359.tsv.gz\n")

# 3. CTRP v2.0 Drug Sensitivity (Fig 8A-D)
ctrp_zip <- file.path(RAW_DIR, "CTRP2", "DataFiles.zip")
ctrp_dir <- file.path(RAW_DIR, "CTRP2", "extracted")
if (!dir.exists(ctrp_dir) || length(list.files(ctrp_dir, recursive = TRUE)) == 0) {
  dir.create(ctrp_dir, recursive = TRUE, showWarnings = FALSE)
  unzip(ctrp_zip, exdir = ctrp_dir)
}
all_files <- list.files(ctrp_dir, recursive = TRUE, full.names = TRUE)
cat("[08a] CTRP2 extracted files:\n", paste(basename(all_files), collapse = "\n"), "\n")

ctrp_expr_file <- all_files[grepl("CTRP2_Expr.*TPM|CTRP2_Expr.*RPKM", basename(all_files), ignore.case = TRUE)][1]
ctrp_res_file  <- all_files[grepl("CTRP2_Res", basename(all_files), ignore.case = TRUE)][1]
if (is.na(ctrp_expr_file) || is.na(ctrp_res_file)) {
  stop("CTRP2 training files not found inside DataFiles.zip!")
}

tr_expr <- as.matrix(readRDS(ctrp_expr_file))
tr_res  <- as.matrix(readRDS(ctrp_res_file))
# Orient tr_expr as genes x CCLs, tr_res as CCLs x drugs
if (ncol(tr_expr) > nrow(tr_expr) && any(rownames(tr_expr) %in% rownames(tr_res))) {
  tr_expr <- t(tr_expr)
}
if (nrow(tr_res) != ncol(tr_expr) && ncol(tr_res) == ncol(tr_expr)) {
  tr_res <- t(tr_res)
}
common_ccls <- intersect(colnames(tr_expr), rownames(tr_res))
tr_expr <- tr_expr[, common_ccls, drop = FALSE]
tr_res  <- tr_res[common_ccls, , drop = FALSE]
# Log2(TPM+1) transform training expression if not already log2-scaled
if (max(tr_expr, na.rm = TRUE) > 50) {
  tr_expr <- log2(pmax(tr_expr, 0) + 1)
}
cat(sprintf("[08a] CTRP2 OSF reconciled: CCLs=%d (paper=835), drugs=%d (paper=481), genes=%d\n",
            ncol(tr_expr), ncol(tr_res), nrow(tr_expr)))

# Filter drugs with <= 20% missing values and non-zero variance
na_frac <- colMeans(is.na(tr_res))
sd_drug <- apply(tr_res, 2, sd, na.rm = TRUE)
keep_drugs <- which(na_frac <= 0.20 & is.finite(sd_drug) & sd_drug > 1e-6)
tr_res_filt <- tr_res[, keep_drugs, drop = FALSE]
cat(sprintf("[08a] CTRP2 drugs passing <=20%% NA & var>0: %d / %d\n", ncol(tr_res_filt), ncol(tr_res)))

# Align common genes between CTRP2 and TCGA-LIHC and filter strictly positive-variance genes in BOTH cohorts
# (prevents sva::ComBat NaN on all-zero genes inside native pRRophetic::calcPhenotype!)
common_genes <- intersect(rownames(tr_expr), rownames(mat_p))
tr_expr_sub <- tr_expr[common_genes, , drop = FALSE]
te_expr_sub <- mat_p[common_genes, , drop = FALSE]
sd_tr <- apply(tr_expr_sub, 1, sd, na.rm = TRUE)
sd_te <- apply(te_expr_sub, 1, sd, na.rm = TRUE)
keep_var <- is.finite(sd_tr) & is.finite(sd_te) & sd_tr > 1e-6 & sd_te > 1e-6
tr_expr_sub <- tr_expr_sub[keep_var, , drop = FALSE]
te_expr_sub <- te_expr_sub[keep_var, , drop = FALSE]
cat(sprintf("[08a] Common positive-variance genes CTRP2 x TCGA-LIHC: %d (from %d)\n", nrow(tr_expr_sub), length(common_genes)))

# Native-first: check if pRRophetic works on R 4.5.0, else fallback cleanly to oncoPredict
use_prrophetic <- FALSE
prr_note <- ""
if (requireNamespace("pRRophetic", quietly = TRUE)) {
  ok_test <- tryCatch({
    suppressPackageStartupMessages(library(pRRophetic))
    d1 <- colnames(tr_res_filt)[1]
    y1 <- tr_res_filt[, d1]
    ok_c <- which(!is.na(y1))
    p1 <- pRRophetic::calcPhenotype(
      trainingExprData = tr_expr_sub[seq_len(min(1000, nrow(tr_expr_sub))), ok_c],
      trainingPtype = y1[ok_c],
      testExprData = te_expr_sub[seq_len(min(1000, nrow(te_expr_sub))), seq_len(10)],
      batchCorrect = "eb",
      powerTransformPhenotype = TRUE,
      removeLowVaryingGenes = 0.2,
      minNumSamples = 10,
      selection = 1,
      printOutput = FALSE
    )
    is.numeric(p1) && length(p1) == 10 && all(is.finite(p1))
  }, error = function(e) {
    prr_note <<- paste("pRRophetic runtime error on R 4.5.0:", conditionMessage(e))
    FALSE
  })
  use_prrophetic <- isTRUE(ok_test)
}
cat(sprintf("[08a] Native pRRophetic::calcPhenotype usable: %s (%s)\n", use_prrophetic, prr_note))

# Run CTRP2 prediction across all filtered drugs (for big-ram 256 GB node; cap at 10 cores + explicit gc())
n_cores <- max(1L, min(10L, detectCores() - 4L))
gc()
pred_mat <- NULL
method_pkg <- if (use_prrophetic) "pRRophetic" else "oncoPredict"

if (use_prrophetic) {
  cat(sprintf("[08a] Running native pRRophetic::calcPhenotype across %d drugs on %d cores ...\n",
              ncol(tr_res_filt), n_cores))
  # Pre-filter low-variance genes once? Keep exact pRRophetic per-drug call on common genes in parallel PSOCK cluster
  cl <- makeCluster(n_cores)
  lp_parent <- .libPaths()
  clusterExport(cl, c("tr_expr_sub", "tr_res_filt", "te_expr_sub", "lp_parent"), envir = environment())
  clusterEvalQ(cl, { .libPaths(lp_parent); suppressPackageStartupMessages(library(pRRophetic)); set.seed(42) })
  drug_names <- colnames(tr_res_filt)
  res_list <- parLapply(cl, drug_names, function(dn) {
    y <- tr_res_filt[, dn]
    ok <- which(!is.na(y))
    if (length(ok) < 20) return(rep(NA_real_, ncol(te_expr_sub)))
    tryCatch({
      as.numeric(pRRophetic::calcPhenotype(
        trainingExprData = tr_expr_sub[, ok, drop = FALSE],
        trainingPtype = y[ok],
        testExprData = te_expr_sub,
        batchCorrect = "eb",
        powerTransformPhenotype = TRUE,
        removeLowVaryingGenes = 0.2,
        minNumSamples = 10,
        selection = 1,
        printOutput = FALSE
      ))
    }, error = function(e) rep(NA_real_, ncol(te_expr_sub)))
  })
  stopCluster(cl)
  pred_mat <- do.call(cbind, res_list)
  rownames(pred_mat) <- colnames(te_expr_sub)
  colnames(pred_mat) <- drug_names
} else {
  cat("[08a] Falling back to oncoPredict::calcPhenotype (documented in receipt) ...\n")
  suppressPackageStartupMessages(library(oncoPredict))
  owd <- getwd()
  tmp_op <- file.path(RUNS_DIR, "oncopredict_tmp")
  dir.create(tmp_op, recursive = TRUE, showWarnings = FALSE)
  setwd(tmp_op)
  oncoPredict::calcPhenotype(
    trainingExprData = tr_expr_sub,
    trainingPtype = tr_res_filt,
    testExprData = te_expr_sub,
    batchCorrect = "eb",
    powerTransformPhenotype = TRUE,
    removeLowVaryingGenes = 0.2,
    minNumSamples = 10,
    printOutput = FALSE,
    removeLowVaringGenesFrom = "rawData"
  )
  setwd(owd)
  op_csv <- file.path(tmp_op, "calcPhenotype_Output", "DrugPredictions.csv")
  op_dt <- fread(op_csv, data.table = FALSE)
  rownames(op_dt) <- op_dt[[1]]
  pred_mat <- as.matrix(op_dt[, -1, drop = FALSE])
  pred_mat <- pred_mat[colnames(te_expr_sub), , drop = FALSE]
}

# Remove any drugs with all NA or zero variance
valid_cols <- which(colMeans(is.finite(pred_mat)) == 1 & apply(pred_mat, 2, sd) > 1e-8)
pred_mat <- pred_mat[, valid_cols, drop = FALSE]
cat(sprintf("[08a] CTRP2 valid predicted drugs: %d\n", ncol(pred_mat)))

# Compute Pearson r, p, FDR, and Wilcoxon MBDS-high vs MBDS-low
mbds_vec <- meta$mbds_raw
grp_vec  <- meta$mbds_group
corr_rows <- lapply(colnames(pred_mat), function(dn) {
  v <- as.numeric(pred_mat[, dn])
  ct <- cor.test(v, mbds_vec, method = "pearson")
  wt <- wilcox.test(v[grp_vec == "MBDS-high"], v[grp_vec == "MBDS-low"])
  data.frame(
    drug = dn,
    r = as.numeric(ct$estimate),
    p_value = as.numeric(ct$p.value),
    mean_auc_high = mean(v[grp_vec == "MBDS-high"]),
    mean_auc_low = mean(v[grp_vec == "MBDS-low"]),
    median_auc_high = median(v[grp_vec == "MBDS-high"]),
    median_auc_low = median(v[grp_vec == "MBDS-low"]),
    wilcox_p = as.numeric(wt$p.value),
    n_patients = length(v),
    method_pkg = method_pkg,
    stringsAsFactors = FALSE
  )
})
corr_df <- rbindlist(corr_rows)
corr_df[, fdr := p.adjust(p_value, method = "BH")]
corr_df[, wilcox_fdr := p.adjust(wilcox_p, method = "BH")]
corr_df[, neg_log10_p := -log10(pmax(p_value, 1e-300))]
corr_df[, direction := ifelse(r < 0, "MBDS_high_sensitive", "MBDS_low_sensitive")]
setorder(corr_df, r)

fwrite(corr_df, file.path(SMALL_DIR, "fig08_ctrp_mbds_corr.tsv"), sep = "\t")
fwrite(corr_df, file.path(HANDOFF_DIR, "ctrp_auc_mbds_corr.tsv"), sep = "\t")

# Extract top 5 negative, top 5 positive, AND paper's 10 named compounds
paper_drugs <- c("semagacestat", "dasatinib", "ML320", "tamatinib", "WZ8040",
                 "oligomycin A", "BRD-K24690302", "ML203", "SU11274", "BRD4132")
top5_neg <- head(corr_df$drug, 5)
top5_pos <- tail(corr_df$drug, 5)
# Match paper drugs case-insensitively
matched_paper <- unlist(lapply(paper_drugs, function(pd) {
  hits <- corr_df$drug[tolower(gsub("[^a-z0-9]", "", corr_df$drug)) == tolower(gsub("[^a-z0-9]", "", pd))]
  if (length(hits) > 0) hits[1] else NA_character_
}))
names(matched_paper) <- paper_drugs
sel_drugs <- unique(na.omit(c(top5_neg, top5_pos, matched_paper)))

top_long <- rbindlist(lapply(sel_drugs, function(dn) {
  data.table(
    patient_id = meta$patient_id,
    mbds_group = meta$mbds_group,
    mbds_raw = meta$mbds_raw,
    drug = dn,
    estimated_auc = as.numeric(pred_mat[, dn]),
    is_top5_neg = dn %in% top5_neg,
    is_top5_pos = dn %in% top5_pos,
    is_paper_named = dn %in% na.omit(matched_paper)
  )
}))
fwrite(top_long, file.path(SMALL_DIR, "fig08_ctrp_top10_auc.tsv"), sep = "\t")

# 4. Plan-A Zero-Fit Frozen Inputs for Fig 8G (TCGA-LIHC n=371, df=369) & Fig 8I (DepMap n=22, df=20)
pts_8g <- data.table(
  patient_id  = as.character(meta$patient_id),
  mbds_score  = as.numeric(meta$mbds_raw),
  cacnb1_expr = as.numeric(meta$CACNB1_expr)
)
lm_8g <- lm(cacnb1_expr ~ mbds_score, data = pts_8g)
grid_8g <- data.frame(
  mbds_score = seq(min(pts_8g$mbds_score), max(pts_8g$mbds_score), length.out = 200L)
)
pr_8g <- predict(lm_8g, newdata = grid_8g, se.fit = TRUE)
tcrit_8g <- qt(0.975, df = pr_8g$df)
ols_8g <- data.table(
  mbds_score = grid_8g$mbds_score,
  fit        = as.numeric(pr_8g$fit),
  se         = as.numeric(pr_8g$se.fit),
  ci_low     = as.numeric(pr_8g$fit - tcrit_8g * pr_8g$se.fit),
  ci_high    = as.numeric(pr_8g$fit + tcrit_8g * pr_8g$se.fit),
  pearson_r  = unname(as.numeric(ct_cacnb1$estimate)),
  p_value    = as.numeric(ct_cacnb1$p.value),
  df         = as.integer(pr_8g$df)
)
p_8g_pts <- file.path(SMALL_DIR, "fig08g_cacnb1_mbds_points.tsv")
p_8g_ols <- file.path(SMALL_DIR, "fig08g_cacnb1_mbds_ols.tsv")
fwrite(pts_8g, p_8g_pts, sep = "\t")
fwrite(ols_8g, p_8g_ols, sep = "\t")

depmap_tsv <- file.path(ROOT, "01_analysis", "cadd", "depmap", "depmap_21q1_hcc_celllines.tsv")
plan_a_assets <- list(
  fig08g_cacnb1_mbds_points = list(
    path = "data_small/fig08g_cacnb1_mbds_points.tsv",
    rows = nrow(pts_8g),
    sha256 = sha256_file(p_8g_pts)
  ),
  fig08g_cacnb1_mbds_ols = list(
    path = "data_small/fig08g_cacnb1_mbds_ols.tsv",
    rows = nrow(ols_8g),
    pearson_r = unname(as.numeric(ct_cacnb1$estimate)),
    p_value = as.numeric(ct_cacnb1$p.value),
    df = as.integer(pr_8g$df),
    t_crit_95 = as.numeric(tcrit_8g),
    sha256 = sha256_file(p_8g_ols)
  )
)
if (file.exists(depmap_tsv)) {
  dm <- fread(depmap_tsv)
  dm_fit_df <- data.frame(
    mbds_score = as.numeric(dm$MBDS_ssGSEA),
    ceres      = as.numeric(dm$CACNB1_CERES)
  )
  ct_8i <- cor.test(dm_fit_df$mbds_score, dm_fit_df$ceres, method = "pearson")
  lm_8i <- lm(ceres ~ mbds_score, data = dm_fit_df)
  grid_8i <- data.frame(
    mbds_score = seq(min(dm_fit_df$mbds_score), max(dm_fit_df$mbds_score), length.out = 200L)
  )
  pr_8i <- predict(lm_8i, newdata = grid_8i, se.fit = TRUE)
  tcrit_8i <- qt(0.975, df = pr_8i$df)
  ols_8i <- data.table(
    mbds_score = grid_8i$mbds_score,
    fit        = as.numeric(pr_8i$fit),
    se         = as.numeric(pr_8i$se.fit),
    ci_low     = as.numeric(pr_8i$fit - tcrit_8i * pr_8i$se.fit),
    ci_high    = as.numeric(pr_8i$fit + tcrit_8i * pr_8i$se.fit),
    pearson_r  = unname(as.numeric(ct_8i$estimate)),
    p_value    = as.numeric(ct_8i$p.value),
    df         = as.integer(pr_8i$df)
  )
  p_8i_ols <- file.path(SMALL_DIR, "fig08i_ceres_mbds_ols.tsv")
  fwrite(ols_8i, p_8i_ols, sep = "\t")
  plan_a_assets$fig08i_ceres_mbds_ols <- list(
    path = "data_small/fig08i_ceres_mbds_ols.tsv",
    upstream_depmap_tsv = "01_analysis/cadd/depmap/depmap_21q1_hcc_celllines.tsv",
    upstream_depmap_sha256 = sha256_file(depmap_tsv),
    rows = nrow(ols_8i),
    n_cell_lines = nrow(dm_fit_df),
    pearson_r = unname(as.numeric(ct_8i$estimate)),
    p_value = as.numeric(ct_8i$p.value),
    df = as.integer(pr_8i$df),
    t_crit_95 = as.numeric(tcrit_8i),
    sha256 = sha256_file(p_8i_ols)
  )
}

# Save receipt with upstream RDS sha256
receipt <- list(
  step = "08a_tcga_mbds_ctrp_handoff",
  seed = 42L,
  upstream_rds = "data_small/objects/tcga_lihc_expr_mbds.rds",
  upstream_rds_sha256 = tcga_rds_sha,
  params_used = list(
    n_tcga_raw_cols = ncol(mat),
    n_tcga_primary_dedup = ncol(mat_p),
    n_tcga_os_complete = sum(meta$has_os_complete),
    n_mbds_genes_input = 16L,
    n_mbds_genes_effective = length(setA) + length(setB),
    ctrp_osf_ccls_input = ncol(tr_expr),
    ctrp_osf_drugs_input = ncol(tr_res),
    ctrp_drugs_effective = ncol(pred_mat),
    ctrp_paper_reference = "835 CCLs x 481 compounds",
    auc_direction = "higher estimated AUC = lower drug sensitivity",
    method_pkg = method_pkg,
    prrophetic_note = prr_note,
    fdr_method = "BH"
  ),
  key_metrics = list(
    cacnb1_mbds_pearson_r = unname(as.numeric(ct_cacnb1$estimate)),
    cacnb1_mbds_p = as.numeric(ct_cacnb1$p.value),
    top5_neg_drugs = as.list(top5_neg),
    top5_pos_drugs = as.list(top5_pos),
    paper_10_drugs_matched = as.list(matched_paper)
  ),
  plan_a_frozen_assets = plan_a_assets
)
write_json(receipt, file.path(RUNS_DIR, "fig08a_d_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[08a] COMPLETE! handoff_drugdesign/ ready.\n")
