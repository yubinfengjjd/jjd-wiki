#!/usr/bin/env Rscript
# Step 10 (Fig 10): Full TCGA PanCanAtlas 32 solid cancers (1 primary tumor per patient)
# 10 MSigDB Hallmarks ssGSEA + MBDS + 500-tree RF + pan-cancer & per-cancer EMT correlations
suppressPackageStartupMessages({
  library(data.table)
  library(GSVA)
  library(msigdbr)
  library(randomForest)
  library(jsonlite)
  library(parallel)
})

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else Sys.getenv("PAPER_ROOT", unset = ".")
RAW_DIR <- file.path(ROOT, "data_raw")
SMALL_DIR <- file.path(ROOT, "data_small")
OBJ_DIR <- file.path(SMALL_DIR, "objects")
RUNS_DIR <- file.path(ROOT, "runs")
dir.create(OBJ_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS_DIR, recursive = TRUE, showWarnings = FALSE)

set.seed(42)

sha256_file <- function(path) {
  if (!file.exists(path)) return(NA_character_)
  if (requireNamespace("digest", quietly = TRUE)) return(digest::digest(file = path, algo = "sha256"))
  NA_character_
}

run_ssgsea_chunked <- function(expr_mat, gsets, chunk_size = 600L, n_cores = 12L) {
  nc <- ncol(expr_mat)
  idx_list <- split(seq_len(nc), ceiling(seq_len(nc) / chunk_size))
  use_param <- exists("ssgseaParam", envir = asNamespace("GSVA"), inherits = FALSE)
  worker <- function(cols) {
    sub <- expr_mat[, cols, drop = FALSE]
    if (use_param) {
      par <- GSVA::ssgseaParam(exprData = sub, geneSets = gsets, normalize = TRUE)
      as.matrix(GSVA::gsva(par, verbose = FALSE))
    } else {
      as.matrix(GSVA::gsva(sub, gsets, method = "ssgsea", ssgsea.norm = TRUE, verbose = FALSE))
    }
  }
  if (n_cores > 1L && length(idx_list) > 1L) {
    cl <- makeCluster(min(n_cores, length(idx_list)))
    on.exit(stopCluster(cl), add = TRUE)
    lp_parent <- .libPaths()
    clusterExport(cl, c("expr_mat", "gsets", "use_param", "lp_parent"), envir = environment())
    clusterEvalQ(cl, { .libPaths(lp_parent); suppressPackageStartupMessages(library(GSVA)) })
    parts <- parLapply(cl, idx_list, worker)
  } else {
    parts <- lapply(idx_list, worker)
  }
  do.call(cbind, parts)
}

expr_path <- file.path(RAW_DIR, "PanCan", "EB++AdjustPANCAN_IlluminaHiSeq_RNASeqV2.geneExp.xena.gz")
surv_path <- file.path(RAW_DIR, "PanCan", "Survival_SupplementalTable_S1_20171025_xena_sp.tsv")

cat("[10] Reading PanCanAtlas clinical S1 ...\n")
surv <- fread(surv_path, data.table = FALSE)
surv$sample_id <- as.character(surv$sample)
surv$patient_id <- substr(surv$sample_id, 1, 12)
surv$cancer_type <- as.character(surv[["cancer type abbreviation"]])
surv$sample_code <- substr(surv$sample_id, 14, 15)

# Keep all 32 malignant solid cancers (exclude LAML)
solid_cancers <- sort(setdiff(unique(na.omit(surv$cancer_type)), c("LAML", "")))
cat(sprintf("[10] Solid cancer types (%d): %s\n", length(solid_cancers), paste(solid_cancers, collapse = ",")))

# Select 1 primary tumor per patient (-01; for SKCM if patient has only -06 and no -01, keep -01 first strictly as primary!)
# Check primary tumor count per cancer type
surv_solid <- surv[surv$cancer_type %in% solid_cancers & surv$sample_code == "01", , drop = FALSE]
# Note: SKCM has ~103 primary (-01) and ~368 metastatic (-06); keep -01 strictly per plan.md ("每患者保留 1 份原发瘤样本")
surv_solid <- surv_solid[!duplicated(surv_solid$patient_id), , drop = FALSE]

cat("[10] Reading PanCanAtlas EB++ expression matrix ...\n")
dt <- fread(expr_path, data.table = FALSE)
genes <- as.character(dt[[1]])
mat <- as.matrix(dt[, -1, drop = FALSE])
storage.mode(mat) <- "double"
rownames(mat) <- genes
rm(dt); gc()

if (!("C11orf1" %in% rownames(mat)) && ("CFAP68" %in% rownames(mat))) {
  rownames(mat)[rownames(mat) == "CFAP68"] <- "C11orf1"
}

keep_samples <- intersect(surv_solid$sample_id, colnames(mat))
surv_use <- surv_solid[match(keep_samples, surv_solid$sample_id), , drop = FALSE]
mat_use <- mat[, keep_samples, drop = FALSE]
rm(mat); gc()

# Collapse any duplicated gene rownames before GSVA (e.g. SLC35E2 in PanCanAtlas EB++!)
if (anyDuplicated(rownames(mat_use))) {
  cat(sprintf("[10] Collapsing %d duplicated gene symbols via limma::avereps ...\n", sum(duplicated(rownames(mat_use)))))
  mat_use <- limma::avereps(mat_use)
}

# Impute sporadic NAs in EB++ PanCan matrix with gene row medians for GSVA stability
na_rows <- which(rowSums(is.na(mat_use)) > 0)
if (length(na_rows) > 0) {
  cat(sprintf("[10] Imputing NAs in %d genes (dropping genes with >20%% NA) ...\n", length(na_rows)))
  keep_g <- rowMeans(is.na(mat_use)) <= 0.20
  mat_use <- mat_use[keep_g, , drop = FALSE]
  na_rows2 <- which(rowSums(is.na(mat_use)) > 0)
  for (ri in na_rows2) {
    v <- mat_use[ri, ]
    v[is.na(v)] <- median(v, na.rm = TRUE)
    mat_use[ri, ] <- v
  }
}
cat(sprintf("[10] PanCanAtlas final primary solid tumor matrix: %d genes x %d patients across %d cancers\n",
            nrow(mat_use), ncol(mat_use), length(unique(surv_use$cancer_type))))

# 10 MSigDB Hallmarks matching Fig 10B + MBDS 16 genes
msig_h <- msigdbr::msigdbr(species = "Homo sapiens", category = "H")
hallmark_map <- c(
  EMT = "HALLMARK_EPITHELIAL_MESENCHYMAL_TRANSITION",
  OXPHO = "HALLMARK_OXIDATIVE_PHOSPHORYLATION",
  Angiogenesis = "HALLMARK_ANGIOGENESIS",
  `DNA repair` = "HALLMARK_DNA_REPAIR",
  Hypoxia = "HALLMARK_HYPOXIA",
  Apoptosis = "HALLMARK_APOPTOSIS",
  `Cell cycle` = "HALLMARK_G2M_CHECKPOINT",
  Glycolysis = "HALLMARK_GLYCOLYSIS",
  Inflammation = "HALLMARK_INFLAMMATORY_RESPONSE",
  `Immune response` = "HALLMARK_INTERFERON_GAMMA_RESPONSE"
)
gsets <- lapply(hallmark_map, function(hname) unique(msig_h$gene_symbol[msig_h$gs_name == hname]))
gsets$MBDS_A <- c("GLIS2", "FSTL3", "ADAMTSL2", "RHBDF1", "RECQL4")
gsets$MBDS_B <- c("AIG1", "BTF3", "MRPL40", "ACOT13", "UNG", "PECR", "C11orf1", "HEBP2", "NAAA", "HERC5", "ANGPT2")

# Compute ssGSEA in parallel chunks across all ~9,000+ patients
n_cores <- max(1L, min(16L, detectCores() - 4L))
cat(sprintf("[10] Computing ssGSEA (10 Hallmarks + MBDS) across %d patients on %d cores ...\n", ncol(mat_use), n_cores))
ss <- run_ssgsea_chunked(mat_use, gsets, chunk_size = 600L, n_cores = n_cores)

scores_df <- data.frame(
  patient_id = surv_use$patient_id,
  sample_id = surv_use$sample_id,
  cancer_type = surv_use$cancer_type,
  mbds_score = as.numeric(ss["MBDS_A", ] - ss["MBDS_B", ]),
  stringsAsFactors = FALSE
)
for (nm in names(hallmark_map)) {
  scores_df[[nm]] <- as.numeric(ss[nm, ])
}

# Save native RDS
pan_rds <- file.path(OBJ_DIR, "fig10_pancancer_scores.rds")
saveRDS(scores_df, pan_rds)
pan_rds_sha <- sha256_file(pan_rds)

# 500-tree Random Forest (MBDS ~ 10 Hallmarks)
cat("[10] Training 500-tree Random Forest for 10 Hallmarks importance ...\n")
rf_x <- scores_df[, names(hallmark_map), drop = FALSE]
colnames(rf_x) <- make.names(names(hallmark_map))
set.seed(42)
rf_fit <- randomForest(x = rf_x, y = scores_df$mbds_score, ntree = 500, importance = TRUE)

oob_df <- data.frame(
  tree = seq_along(rf_fit$mse),
  oob_mse = as.numeric(rf_fit$mse)
)
fwrite(oob_df, file.path(SMALL_DIR, "fig10_rf500_oob_error.tsv"), sep = "\t")

imp_mat <- importance(rf_fit)
imp_df <- data.frame(
  hallmark = names(hallmark_map),
  importance_inc_mse = as.numeric(imp_mat[, "%IncMSE"]),
  inc_node_purity = as.numeric(imp_mat[, "IncNodePurity"]),
  stringsAsFactors = FALSE
)
imp_df <- imp_df[order(-imp_df$importance_inc_mse), ]
imp_df$rank <- seq_len(nrow(imp_df))
fwrite(imp_df, file.path(SMALL_DIR, "fig10_rf500_hallmark_importance.tsv"), sep = "\t")
cat("[10] Top 3 RF hallmarks:", paste(head(imp_df$hallmark, 3), collapse = ", "), "\n")

# Export scatter table & correlations (pooled + 32 cancers)
scatter_df <- data.frame(
  patient_id = scores_df$patient_id,
  cancer_type = scores_df$cancer_type,
  mbds_score = round(scores_df$mbds_score, 5),
  emt_score = round(scores_df$EMT, 5),
  stringsAsFactors = FALSE
)
fwrite(scatter_df, file.path(SMALL_DIR, "fig10_pancancer_32cancers_mbds_emt.tsv"), sep = "\t")

calc_corr <- function(df, label) {
  cp <- cor.test(df$mbds_score, df$emt_score, method = "pearson")
  cs <- cor.test(df$mbds_score, df$emt_score, method = "spearman", exact = FALSE)
  data.frame(
    cancer_type = label,
    n_patients = nrow(df),
    pearson_r = as.numeric(cp$estimate),
    pearson_p = as.numeric(cp$p.value),
    spearman_rho = as.numeric(cs$estimate),
    spearman_p = as.numeric(cs$p.value),
    stringsAsFactors = FALSE
  )
}
corr_list <- c(
  list(calc_corr(scatter_df, "ALL_32_SOLID")),
  lapply(sort(unique(scatter_df$cancer_type)), function(ct) calc_corr(scatter_df[scatter_df$cancer_type == ct, ], ct))
)
corr_df <- rbindlist(corr_list)
corr_df[cancer_type != "ALL_32_SOLID", pearson_fdr := p.adjust(pearson_p, method = "BH")]
corr_df[cancer_type != "ALL_32_SOLID", spearman_fdr := p.adjust(spearman_p, method = "BH")]
fwrite(corr_df, file.path(SMALL_DIR, "fig10_pancancer_32cancers_corr.tsv"), sep = "\t")

# Plan-A Zero-Fit Frozen Inputs for Fig 10C (OLS 95% CI df=9674 + bounded marginal 1D densities n=256)
ct_10c <- cor.test(scatter_df$mbds_score, scatter_df$emt_score, method = "pearson")
lm_10c <- lm(emt_score ~ mbds_score, data = scatter_df)
grid_10c <- data.frame(
  mbds_score = seq(min(scatter_df$mbds_score), max(scatter_df$mbds_score), length.out = 200L)
)
pr_10c_se <- predict(lm_10c, newdata = grid_10c, se.fit = TRUE)
pr_10c_ci <- predict(lm_10c, newdata = grid_10c, interval = "confidence", level = 0.95)
ols_10c <- data.table(
  mbds_score = grid_10c$mbds_score,
  fit        = as.numeric(pr_10c_ci[, "fit"]),
  se         = as.numeric(pr_10c_se$se.fit),
  ci_low     = as.numeric(pr_10c_ci[, "lwr"]),
  ci_high    = as.numeric(pr_10c_ci[, "upr"]),
  pearson_r  = unname(as.numeric(ct_10c$estimate)),
  p_value    = as.numeric(ct_10c$p.value),
  df         = as.integer(pr_10c_se$df)
)
p_10c_ols <- file.path(SMALL_DIR, "fig10c_pancancer_ols.tsv")
fwrite(ols_10c, p_10c_ols, sep = "\t")

d_10c_x <- stats::density(scatter_df$mbds_score, from = min(scatter_df$mbds_score), to = max(scatter_df$mbds_score), n = 256L)
d_10c_y <- stats::density(scatter_df$emt_score,  from = min(scatter_df$emt_score),  to = max(scatter_df$emt_score),  n = 256L)
den_10c <- rbindlist(list(
  data.table(axis = "mbds_score", coord = as.numeric(d_10c_x$x), density = pmax(as.numeric(d_10c_x$y), 0)),
  data.table(axis = "emt_score",  coord = as.numeric(d_10c_y$x), density = pmax(as.numeric(d_10c_y$y), 0))
))
p_10c_den <- file.path(SMALL_DIR, "fig10c_pancancer_marginal_density.tsv")
fwrite(den_10c, p_10c_den, sep = "\t")

# Plan-A Zero-Fit Frozen OLS Trendline Endpoints for Fig 10D (32 solid cancers)
ols_10d_rows <- lapply(sort(unique(as.character(scatter_df$cancer_type))), function(ct_name) {
  sub <- scatter_df[scatter_df$cancer_type == ct_name, , drop = FALSE]
  fit <- lm(emt_score ~ mbds_score, data = sub)
  co  <- coef(fit)
  x_s <- min(sub$mbds_score)
  x_e <- max(sub$mbds_score)
  pr  <- as.numeric(predict(fit, newdata = data.frame(mbds_score = c(x_s, x_e))))
  ct  <- cor.test(sub$mbds_score, sub$emt_score, method = "pearson")
  data.table(
    cancer_type = ct_name,
    n_samples   = as.integer(nrow(sub)),
    x_start     = x_s,
    y_start     = pr[1],
    x_end       = x_e,
    y_end       = pr[2],
    intercept   = unname(as.numeric(co[1])),
    slope       = unname(as.numeric(co[2])),
    pearson_r   = unname(as.numeric(ct$estimate)),
    p_value     = as.numeric(ct$p.value)
  )
})
ols_10d <- rbindlist(ols_10d_rows)
p_10d_ols <- file.path(SMALL_DIR, "fig10d_32cancers_ols_lines.tsv")
fwrite(ols_10d, p_10d_ols, sep = "\t")

cat(sprintf("[10] Pooled 32 solid cancers (n=%d): r=%.4f, p=%.3e | CHOL: r=%.4f | LIHC: r=%.4f\n",
            nrow(scatter_df),
            corr_df[cancer_type == "ALL_32_SOLID"]$pearson_r,
            corr_df[cancer_type == "ALL_32_SOLID"]$pearson_p,
            corr_df[cancer_type == "CHOL"]$pearson_r,
            corr_df[cancer_type == "LIHC"]$pearson_r))

receipt <- list(
  step = "10_pancancer_32cancers_emt_rf",
  seed = 42L,
  upstream_rds = "data_small/objects/fig10_pancancer_scores.rds",
  upstream_rds_sha256 = pan_rds_sha,
  params_used = list(
    n_cancers_effective = length(unique(scatter_df$cancer_type)),
    n_patients_input = nrow(surv_solid),
    n_patients_effective = nrow(scatter_df),
    dedup_rule = "1 primary solid tumor (-01) per unique 12-char TCGA patient; LAML excluded",
    rf_ntree = 500L,
    fdr_method = "BH",
    fig10c_ols_grid_n = 200L,
    fig10c_ols_df = as.integer(pr_10c_se$df),
    fig10c_marginal_density_n = 256L,
    fig10d_ols_cancers_n = nrow(ols_10d)
  ),
  key_metrics = list(
    top1_hallmark = imp_df$hallmark[1],
    pooled_pearson_r = corr_df[cancer_type == "ALL_32_SOLID"]$pearson_r,
    chol_pearson_r = corr_df[cancer_type == "CHOL"]$pearson_r,
    lihc_pearson_r = corr_df[cancer_type == "LIHC"]$pearson_r
  ),
  plan_a_frozen_assets = list(
    fig10c_pancancer_ols = list(
      path = "data_small/fig10c_pancancer_ols.tsv",
      rows = nrow(ols_10c),
      pearson_r = unname(as.numeric(ct_10c$estimate)),
      p_value = as.numeric(ct_10c$p.value),
      df = as.integer(pr_10c_se$df),
      sha256 = sha256_file(p_10c_ols)
    ),
    fig10c_pancancer_marginal_density = list(
      path = "data_small/fig10c_pancancer_marginal_density.tsv",
      rows = nrow(den_10c),
      sha256 = sha256_file(p_10c_den)
    ),
    fig10d_32cancers_ols_lines = list(
      path = "data_small/fig10d_32cancers_ols_lines.tsv",
      rows = nrow(ols_10d),
      total_n_samples = sum(ols_10d$n_samples),
      sha256 = sha256_file(p_10d_ols)
    )
  )
)
write_json(receipt, file.path(RUNS_DIR, "fig10_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[10] COMPLETE!\n")
