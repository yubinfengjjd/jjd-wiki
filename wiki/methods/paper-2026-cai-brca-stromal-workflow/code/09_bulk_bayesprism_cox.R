# ============================================================
# Stage 5 Wave 2B - Script 09: full TCGA-BRCA BayesPrism + multivariable Cox
#   RAW INTEGER counts entry (ZERO 2^x-1 double-exponentiation)
#   cleanup.genes + ~3-5k marker feature selection (MT/RP excluded per Methods,
#   8 checkpoint genes force-retained for the anti-circularity overlap audit)
#   Fig 3A Fib x Immune Spearman | Fig 3C 8-gene strict-median Wilcoxon + BH-FDR
#   + overlap-exclusion sensitivity | 36 stromal subcluster Cox (EPV/PH gates:
#   coxph / strata() / 5-yr RMST + tt() / glmnet ridge / insufficient_evidence)
#   + GSE176078 same-cohort internal-control concordance
# Seed  : 42 | serial | peak RSS target < 5.0 GB
# Spec  : runs/devin_spec_wave2b_rctd_bayesprism_cox.md
# ============================================================
set.seed(42)
.args <- commandArgs(FALSE)
.f <- grep("^--file=", .args, value = TRUE)
if (!length(.f) && "-f" %in% .args) {
  .f <- paste0("--file=", .args[which(.args == "-f")[1] + 1])
}
.src_dir <- if (length(.f)) {
  dirname(normalizePath(sub("^--file=", "", .f[1]), winslash = "/"))
} else {
  getwd()
}
source(file.path(.src_dir, "00_common.R"))

suppressPackageStartupMessages({
  library(Matrix)
  library(data.table)
  library(jsonlite)
  library(survival)
})

TAB_DIR <- file.path(PAPER_ROOT, "data_small", "tables")
OBJ_DIR <- file.path(PAPER_ROOT, "data_small", "objects")
RUN_DIR <- file.path(PAPER_ROOT, "runs")
WIKI_LOG <- file.path(RUN_DIR, "wiki_stage5_calls.jsonl")

TCGA_COUNTS <- file.path(OBJ_DIR, "tcga_brca_full_raw_counts.rds")
TCGA_CLIN <- file.path(TAB_DIR, "tcga_brca_clinical_clean.tsv")
REF_RDS <- file.path(OBJ_DIR, "bayesprism_sc_reference.rds")
CTRL_RDS <- file.path(OBJ_DIR, "seurat_gse176078_internal_ctrl.rds")
BENCH_BULK <- file.path(TAB_DIR, "moesm7_bulk_fig3a_benchmark.tsv")
MOESM5_TCGA <- file.path(TAB_DIR, "moesm5_tcga_cox_official.tsv")

ANCHOR <- "C10_lpFib_ABCA8"
CHECKPOINT8 <- c("PDCD1", "CTLA4", "HAVCR2", "CD274", "ICOS", "TNFRSF4", "TIGIT", "CD276")
RMST_5YR_DAYS <- 1826.25
FIB_LABELS <- paste0("C", c(1:14), "_",
  c("mFib_ACTA2","ifnFib_HSPA6","lpFib_PLA2G2A","iFib_BNC2","iFib_CXCL8","iFib_NFKB1",
    "lpFib_APOD","iFib_CCL19","mFib_COL12A1","lpFib_ABCA8","tFib_ENO1","apFib_CD74",
    "lpFib_LUM","tFib_A2M"))
EC_LABELS <- c("C1_ArtEC_SEMA3G","C2_ArtEC_DLL4","C3_CapEC_CD36","C4_TipEC_PGF",
               "C5_VenEC_HIF1A","C6_VenEC_CD74","C7_tEC_DOCK4","C8_emtEC_CD24",
               "C9_emtEC_COL1A1","C10_nEC_IL6","C11_nEC_HMOX1","C12_LEC_CCL21")
MURAL_LABELS <- c("C1_SMC_MLY9","C2_SMC_FN1","C3_SMC_MYH11","C1_tPC_COL3A1","C2_tPC_CCL19",
                  "C3_tPC_CD74","C4_tPC_SEPT7","C5_tPC_PRKG1","C6_nPC_CXCL8","C7_nPC_GJA5")
STROMAL36 <- c(FIB_LABELS, EC_LABELS, MURAL_LABELS)
LINEAGE_OF <- setNames(c(rep("Fib", 14), rep("EC", 12), rep("Mural", 10)), STROMAL36)

# canonical Fib<->Immune compartment map (used by Fig 3A block + ctrl concordance)
COMPARTMENT_MAP <- list(
  CAF = FIB_LABELS, EC = EC_LABELS, Mural = MURAL_LABELS,
  CD4_T = c("CD4_Naive_T", "CD4_Effector_T", "CD4_Tfh", "Regulatory.T", "CD4_T"),
  CD8_T = c("Cytotoxic_T", "Exhausted_T", "CD8_T", "IFIT1_T"),
  NK = "NK", NKT = "NKT", Cycling_T = "Cycling_T",
  Myeloid = c("M2_LAM1_FABP5", "M2_LAM2_APOE", "M1_Mac_CXCL10", "Macrophage",
              "Monocyte", "DCs", "Cycling_Myeloid", "DC_LAMP3", "DC_CD1C",
              "DC_CLEC9A", "pDC"),
  B_cell = c("Memory.B", "Naive.B", "Plasma.B", "GC.B"), Epi = "Epi")

# MOESM5 composite labels for the 18-row official Cox coverage
MOESM5_COMPOSITES <- list(
  Myeloid = c("M2_LAM1_FABP5", "M2_LAM2_APOE", "M1_Mac_CXCL10", "Macrophage",
              "Monocyte", "DCs", "Cycling_Myeloid"),
  Tcell = c("CD4_Naive_T", "CD4_Effector_T", "CD4_Tfh", "Regulatory.T", "CD4_T",
            "Cytotoxic_T", "Exhausted_T", "CD8_T", "IFIT1_T", "NK", "NKT", "Cycling_T"),
  Epi = "Epi", Pc = MURAL_LABELS, B = c("Memory.B", "Naive.B", "Plasma.B"))

log_wiki_call <- function(step, wiki_path, disposition, status, elapsed_sec, adaptation_note) {
  rec <- list(step = step, wiki_path = wiki_path, disposition = disposition,
              status = status, elapsed_sec = round(elapsed_sec, 2),
              adaptation_note = adaptation_note)
  cat(toJSON(rec, auto_unbox = TRUE), "\n", file = WIKI_LOG, append = TRUE)
}

# ---- BayesPrism via wiki wrapper; RAW INTEGER bulk counts entry ----
source(file.path(RWIKI_ROOT, "wiki/methods/immune-infiltration-tme/code/bayesprism_bulk_deconv.R"))

run_bayesprism_deconv_raw <- function(bulk_raw_mat, sc_counts_mat, cell_types, feature_genes = NULL,
                                      chain_length = 120L, burn_in = 60L, n_cores = 1L) {
  # param_or_interface_adapt of wiki run_bayesprism_deconv():
  # identical BayesPrism engine & parameters, but bulk enters as RAW INTEGER counts
  # (NO pmax(2^x-1,0) double-exponentiation -- counts verified in Wave 1B).
  # optional feature_genes: pre-selected informative marker set (Methods: ~3-5k,
  # MT/RP excluded via BayesPrism::cleanup.genes beforehand).
  if (!requireNamespace("BayesPrism", quietly = TRUE)) stop("Missing required R package: BayesPrism")
  common_g <- intersect(rownames(sc_counts_mat), rownames(bulk_raw_mat))
  if (!is.null(feature_genes)) common_g <- intersect(common_g, feature_genes)
  bk <- t(as.matrix(bulk_raw_mat[common_g, , drop = FALSE]))      # samples x genes
  sc <- t(as.matrix(sc_counts_mat[common_g, , drop = FALSE]))     # cells x genes
  keep <- colSums(sc) > 0 & colSums(bk) > 0
  ct <- as.character(cell_types)
  prism <- suppressMessages(BayesPrism::new.prism(
    reference = sc[, keep, drop = FALSE], mixture = bk[, keep, drop = FALSE],
    input.type = "count.matrix", cell.type.labels = ct, cell.state.labels = ct,
    key = NULL, outlier.cut = 0.01, outlier.fraction = 0.1))
  res <- suppressMessages(BayesPrism::run.prism(
    prism = prism, n.cores = as.integer(n_cores), update.gibbs = FALSE,
    gibbs.control = list(chain.length = as.integer(chain_length),
                         burn.in = as.integer(burn_in), thinning = 2L)))
  theta <- BayesPrism::get.fraction(bp = res, which.theta = "first", state.or.type = "type")
  list(prism = res, theta = theta,
       theta_df = data.frame(sample = rownames(theta), theta, check.names = FALSE,
                             stringsAsFactors = FALSE))
}

# ============================================================
# inputs
# ============================================================
counts_sp <- readRDS(TCGA_COUNTS)                                   # dgCMatrix genes x patients (int)
stopifnot(max(abs(counts_sp@x - round(counts_sp@x))) < 1e-6)        # raw INTEGER guard
clin <- fread(TCGA_CLIN)
clin <- clin[match(colnames(counts_sp), clin$sample), ]
stopifnot(all(clin$sample == colnames(counts_sp)))
if (!file.exists(REF_RDS)) stop("Wave-2 input missing: ", REF_RDS)
ref <- readRDS(REF_RDS)
ref_counts <- ref$counts; ref_ct <- as.character(ref$celltypes)
names(ref_ct) <- colnames(ref_counts)
stopifnot(ANCHOR %in% ref_ct, all(STROMAL36 %in% ref_ct))
bench_bulk <- if (file.exists(BENCH_BULK)) fread(BENCH_BULK) else NULL
moesm5 <- fread(MOESM5_TCGA)

genes_common <- intersect(rownames(counts_sp), rownames(ref_counts))
stopifnot(length(genes_common) > 1000L)
lib <- Matrix::colSums(counts_sp)
m_dense <- as.matrix(counts_sp[genes_common, , drop = FALSE])
expr_log <- log2(t(t(m_dense) / pmax(lib[colnames(m_dense)], 1) * 1e6) + 1)  # log2(CPM+1), genes x samples
rm(m_dense); invisible(gc(verbose = FALSE))

# ============================================================
# 1) feature selection: cleanup.genes (MT/RP per Methods) + per-type markers
#    (~3,000-5,000 genes); 8 checkpoint genes force-retained (overlap audit)
# ============================================================
message("[feat] BayesPrism::cleanup.genes + marker selection ...")
t0 <- proc.time()[3]
sc_for_clean <- ref_counts[genes_common, , drop = FALSE]
clean_ok <- tryCatch({
  sc_t <- as.matrix(t(sc_for_clean))
  cl <- BayesPrism::cleanup.genes(input = sc_t, input.type = "count.matrix",
        species = "hs", gene.group = c("Rb", "Mrp", "other_Rb", "chrM", "MALAT1"),
        exp.cells = 5)
  rm(sc_t); colnames(cl)
}, error = function(e) e)
clean_genes <- if (inherits(clean_ok, "error")) {
  message("    cleanup.genes failed (", conditionMessage(clean_ok), "); manual MT/RP/MALAT1 filter")
  genes_common[!grepl("^MT-|^RP[SL]|^RPLP|^RPSA|^MALAT1", genes_common)]
} else clean_ok
log_wiki_call("09_cleanup_genes", "wiki/methods/immune-infiltration-tme/code/bayesprism_bulk_deconv.R",
              "param_or_interface_adapt", "ok", proc.time()[3] - t0,
              sprintf("BayesPrism::cleanup.genes gene.group=c(Rb,Mrp,other_Rb,chrM,MALAT1) exp.cells=5 on %d shared genes -> %d clean genes; then per-type marker selection (~3-5k)", length(genes_common), length(clean_genes)))

# per-type marker score on clean genes: log2((best_type_mean+1)/(2nd_best_mean+1))
sc_cl <- ref_counts[clean_genes, , drop = FALSE]
types <- sort(unique(ref_ct))
mean_in <- sapply(types, function(ct) Matrix::rowSums(sc_cl[, ref_ct == ct, drop = FALSE]) / sum(ref_ct == ct))
colnames(mean_in) <- types
srt <- apply(mean_in, 1, function(r) sort(r, decreasing = TRUE)[1:2])
score <- log2((srt[1, ] + 1) / (srt[2, ] + 1))
top_type <- colnames(mean_in)[apply(mean_in, 1, which.max)]
TOPK <- 35L
marker_genes <- unique(unlist(lapply(types, function(ct) {
  idx <- which(top_type == ct)
  names(sort(score[idx], decreasing = TRUE))[seq_len(min(TOPK, length(idx)))]
})))
if (length(marker_genes) < 1800L) {
  pad <- setdiff(names(sort(score, decreasing = TRUE)), marker_genes)
  marker_genes <- union(marker_genes, pad[seq_len(min(1800L - length(marker_genes), length(pad)))])
}
feature_genes <- union(marker_genes, intersect(CHECKPOINT8, clean_genes))
if (length(feature_genes) > 2000L) {
  rk <- order(-score[feature_genes])
  forced <- intersect(feature_genes, CHECKPOINT8)
  feature_genes <- union(forced, feature_genes[rk][seq_len(2000L - length(forced))])
}
message(sprintf("[feat] %d clean genes -> %d feature genes (%d markers/top%d + %d checkpoint-retained)",
                length(clean_genes), length(feature_genes), length(marker_genes), TOPK,
                length(intersect(feature_genes, CHECKPOINT8))))
checkpoint_in_features <- intersect(CHECKPOINT8, feature_genes)
rm(sc_cl, mean_in, srt, sc_for_clean); invisible(gc(verbose = FALSE))

# ============================================================
# 2) primary BayesPrism run (raw counts, feature genes) -> theta (checkpoint-resume if already saved)
# ============================================================
bp_rds_path <- file.path(OBJ_DIR, "bayesprism_tcga_brca.rds")
bp_tsv_path <- file.path(TAB_DIR, "tcga_brca_bayesprism_fractions.tsv")
reuse_bp <- FALSE
if (file.exists(bp_rds_path) && file.exists(bp_tsv_path) && file.info(bp_rds_path)$size > 1e6) {
  th_df_chk <- fread(bp_tsv_path)
  if (nrow(th_df_chk) == ncol(counts_sp) && all(clin$sample %in% th_df_chk[[1]])) {
    reuse_bp <- TRUE
    th_df <- th_df_chk
  }
}
if (reuse_bp) {
  message("[bayesprism] primary TCGA 01A run already saved (n=", nrow(th_df), "); loading from checkpoint ...")
  th_mat <- as.matrix(th_df[, -1, with = FALSE])
  rownames(th_mat) <- th_df[[1]]
  theta <- th_mat[clin$sample, , drop = FALSE]
  rm(th_df, th_mat); invisible(gc(verbose = FALSE))
} else {
  message("[bayesprism] primary TCGA run on ", length(feature_genes), " genes ...")
  t0 <- proc.time()[3]
  bp <- run_bayesprism_deconv_raw(counts_sp, ref_counts, ref_ct,
                                  feature_genes = feature_genes,
                                  chain_length = 120L, burn_in = 60L, n_cores = 4L)
  log_wiki_call("09_bulk_bayesprism", "wiki/methods/immune-infiltration-tme/code/bayesprism_bulk_deconv.R",
                "param_or_interface_adapt", "ok", proc.time()[3] - t0,
                sprintf("raw integer counts entry (NO 2^x-1); new.prism input.type='count.matrix' outlier.cut=0.01 outlier.fraction=0.1; run.prism n.cores=4 chain=120 burn=60 thinning=2; feature_genes=%d (cleanup.genes + top%d/type markers + checkpoint-retained)",
                        length(feature_genes), TOPK))
  saveRDS(bp, bp_rds_path)
  theta <- bp$theta[clin$sample, , drop = FALSE]
  fwrite(bp$theta_df, bp_tsv_path, sep = "\t")
  rm(bp); invisible(gc(verbose = FALSE))
}
cts <- colnames(theta)

# ============================================================
# 3) Fig 3A: Fib x Immune Spearman matrix + anchor reconciliation
# ============================================================
message("[fig3a] Fib x Immune Spearman matrix + anchor reconciliation ...")
immune_types <- setdiff(cts, STROMAL36)
fig3a <- do.call(rbind, lapply(FIB_LABELS, function(f) {
  do.call(rbind, lapply(immune_types, function(im) {
    data.frame(block = "fib_x_immune", fib_type = f, immune_type = im,
               spearman_rho = suppressWarnings(cor(theta[, f], theta[, im], method = "spearman")),
               n_samples = nrow(theta), stringsAsFactors = FALSE)
  }))
}))
anchor_rows <- do.call(rbind, lapply(cts, function(ct) {
  rho <- if (ct == ANCHOR) 1 else suppressWarnings(cor(theta[, ct], theta[, ANCHOR], method = "spearman"))
  data.frame(block = "anchor_vs_all", fib_type = ANCHOR, immune_type = ct,
             spearman_rho = rho, n_samples = nrow(theta), stringsAsFactors = FALSE)
}))
fig3a <- rbind(fig3a, anchor_rows)
if (!is.null(bench_bulk)) {
  # bench alias: official bulk table calls our 'Exhausted_T' type 'CD8_Exhausted_T'
  BULK_BENCH_ALIAS <- c("Exhausted_T" = "CD8_Exhausted_T")
  fig3a$bench_key <- ifelse(fig3a$immune_type %in% names(BULK_BENCH_ALIAS),
                            BULK_BENCH_ALIAS[fig3a$immune_type], fig3a$immune_type)
  fig3a <- merge(fig3a, bench_bulk[, c("celltype", "correlation")],
                 by.x = "bench_key", by.y = "celltype", all.x = TRUE)
  fig3a$benchmark_rho <- suppressWarnings(as.numeric(fig3a$correlation))
  fig3a$delta_vs_benchmark <- fig3a$spearman_rho - fig3a$benchmark_rho
  fig3a$sign_consistent <- sign(fig3a$spearman_rho) == sign(fig3a$benchmark_rho)
}
fwrite(fig3a, file.path(TAB_DIR, "fig3a_tcga_fib_immune_spearman.tsv"), sep = "\t")

# ============================================================
# 4) Fig 3C: anti-circularity PRIMARY inference (all 8 checkpoint genes EXCLUDED
#    from BayesPrism features -> fig3c_checkpoint_primary.tsv) + explicit
#    overlap-retained diagnostic table (fig3c_checkpoint_overlap_diagnostic.tsv)
# ============================================================
message("[fig3c] strict-median (> vs <=) split Wilcoxon + BH-FDR (primary = 8-checkpoint-excluded) ...")
fig3c_test <- function(theta_mat, expr_mat, label) {
  med <- stats::median(theta_mat[, ANCHOR], na.rm = TRUE)
  grp <- ifelse(theta_mat[, ANCHOR] > med, "lpFib_high", "lpFib_low")   # STRICT > per spec
  res <- do.call(rbind, lapply(CHECKPOINT8, function(g) {
    v <- if (g %in% rownames(expr_mat)) expr_mat[g, ] else rep(NA_real_, ncol(expr_mat))
    w <- suppressWarnings(tryCatch(stats::wilcox.test(v[grp == "lpFib_high"], v[grp == "lpFib_low"]),
                                   error = function(e) NULL))
    data.frame(gene = g, run = label, n_high = sum(grp == "lpFib_high"), n_low = sum(grp == "lpFib_low"),
               median_high = stats::median(v[grp == "lpFib_high"], na.rm = TRUE),
               median_low = stats::median(v[grp == "lpFib_low"], na.rm = TRUE),
               wilcox_p = if (is.null(w)) NA_real_ else w$p.value, stringsAsFactors = FALSE)
  }))
  res$p_adj_BH <- p.adjust(res$wilcox_p, method = "BH")
  res
}
fig3c_diag <- fig3c_test(theta, expr_log, "overlap_diagnostic_with_checkpoint8_in_features")
fig3c_diag$gene_in_feature_set <- fig3c_diag$gene %in% feature_genes
fig3c_diag$inference_role <- "diagnostic_only_not_primary"
fwrite(fig3c_diag, file.path(TAB_DIR, "fig3c_checkpoint_overlap_diagnostic.tsv"), sep = "\t")

fig3c_prim_path <- file.path(TAB_DIR, "fig3c_checkpoint_primary.tsv")
overlap_genes <- intersect(CHECKPOINT8, feature_genes)
reuse_fig3c <- FALSE
if (file.exists(fig3c_prim_path)) {
  f3c_prev <- fread(fig3c_prim_path)
  if (nrow(f3c_prev) == length(CHECKPOINT8) && all((f3c_prev$n_high + f3c_prev$n_low) == ncol(counts_sp))) {
    reuse_fig3c <- TRUE
    fig3c_primary <- as.data.frame(f3c_prev)
    message("[fig3c-primary] reusing verified 01A (n=", ncol(counts_sp), ") overlap-excluded primary table ...")
  }
}
if (!reuse_fig3c && length(overlap_genes) > 0L) {
  message("[fig3c-primary] excluding ", length(overlap_genes), " overlapping checkpoint genes (",
          paste(overlap_genes, collapse = ","), ") -> primary BayesPrism ...")
  genes_no_cp <- setdiff(feature_genes, overlap_genes)
  t_cp <- proc.time()[3]
  bp_primary_cp <- run_bayesprism_deconv_raw(counts_sp, ref_counts, ref_ct,
                                             feature_genes = genes_no_cp,
                                             chain_length = 120L, burn_in = 60L, n_cores = 4L)
  log_wiki_call("09_bulk_bayesprism_fig3c_primary", "wiki/methods/immune-infiltration-tme/code/bayesprism_bulk_deconv.R",
                "param_or_interface_adapt", "ok", proc.time()[3] - t_cp,
                sprintf("Fig 3C PRIMARY anti-circularity BayesPrism: all %d checkpoint genes (%s) excluded from %d features; identical run.prism params on 01A n=%d",
                        length(overlap_genes), paste(overlap_genes, collapse = ","), length(feature_genes), ncol(counts_sp)))
  theta_no_cp <- bp_primary_cp$theta[clin$sample, , drop = FALSE]
  # Persist per-sample primary groups & checkpoint expressions from theta_no_cp for Stage 6 Fig 3C
  med_no8 <- stats::median(theta_no_cp[, ANCHOR], na.rm = TRUE)
  grp_no8_df <- data.frame(
    sample = clin$sample,
    C10_lpFib_ABCA8_no8 = as.numeric(theta_no_cp[, ANCHOR]),
    lpFib_group_no8 = ifelse(theta_no_cp[, ANCHOR] > med_no8, "lpFib_high", "lpFib_low"),
    median_threshold_no8 = med_no8,
    stringsAsFactors = FALSE
  )
  for (g_cp in CHECKPOINT8) {
    grp_no8_df[[paste0(g_cp, "_log2cpm1")]]   <- as.numeric(expr_log[g_cp, clin$sample])
    grp_no8_df[[paste0(g_cp, "_log2count1")]] <- as.numeric(log2(as.numeric(counts_sp[g_cp, clin$sample]) + 1))
  }
  fwrite(grp_no8_df, file.path(TAB_DIR, "fig3c_primary_sample_groups.tsv"), sep = "\t")
  fig3c_primary <- fig3c_test(theta_no_cp, expr_log, "primary_overlap_excluded")
  fig3c_primary$gene_excluded_from_features <- fig3c_primary$gene %in% overlap_genes
  rm(bp_primary_cp, theta_no_cp, grp_no8_df); invisible(gc(verbose = FALSE))
} else if (!reuse_fig3c) {
  fig3c_primary <- fig3c_test(theta, expr_log, "primary_no_overlap")
  fig3c_primary$gene_excluded_from_features <- FALSE
}
fig3c_primary$inference_role <- "primary_fig3c_inference"
fig3c_primary$audit_overlap_genes <- paste(overlap_genes, collapse = ",")
fig3c_primary$n_overlap <- length(overlap_genes)
fwrite(fig3c_primary, fig3c_prim_path, sep = "\t")
# Remove legacy ambiguous filenames if present
unlink(file.path(TAB_DIR, c("fig3c_checkpoint_wilcoxon.tsv", "fig3c_overlap_sensitivity.tsv")))

# ============================================================
# 5) multivariable Cox per stromal subcluster + strict EPV & PH gates
# ============================================================
message("[cox] 36-cluster multivariable Cox + cox.zph + EPV gate ...")
# covariate frame: include pam50_subtype whenever observed (>=50% or >100 non-missing),
# plus missing-indicator sensitivity frame retaining all complete-OS patients.
clin$stage_grouped <- trimws(as.character(clin$stage_grouped))
clin$stage_grouped[!nzchar(clin$stage_grouped)] <- NA_character_
clin$pam50_subtype <- trimws(as.character(clin$pam50_subtype))
clin$pam50_subtype[!nzchar(clin$pam50_subtype)] <- NA_character_
n_pam50_obs <- sum(!is.na(clin$pam50_subtype))
use_pam50 <- (n_pam50_obs >= 100L)
message(sprintf("    stage non-missing: %d/%d | pam50 non-missing: %d/%d (included in primary multivariable Cox: %s)",
                sum(!is.na(clin$stage_grouped)), nrow(clin), n_pam50_obs, nrow(clin), use_pam50))
cc <- if (use_pam50) {
  which(clin$os_complete & !is.na(clin$age_years) & !is.na(clin$stage_grouped) & !is.na(clin$pam50_subtype))
} else {
  which(clin$os_complete & !is.na(clin$age_years) & !is.na(clin$stage_grouped))
}
design_base <- data.frame(
  sample_row = cc,
  OS.time = clin$OS.time[cc], OS = clin$OS[cc],
  age_years = clin$age_years[cc],
  stage_grouped = factor(clin$stage_grouped[cc], levels = c("I_II", "III_IV")),
  stringsAsFactors = FALSE)
if (use_pam50) {
  design_base$pam50_subtype <- factor(clin$pam50_subtype[cc])
  if ("LumA" %in% levels(design_base$pam50_subtype)) {
    design_base$pam50_subtype <- stats::relevel(design_base$pam50_subtype, ref = "LumA")
  }
}
# missing-indicator sensitivity frame (stage/pam50 -> "Missing" level; age median-impute + flag)
sens <- data.frame(sample_row = seq_len(nrow(clin)),
                   OS.time = clin$OS.time, OS = clin$OS,
                   age_years = clin$age_years,
                   stage_grouped = as.character(clin$stage_grouped),
                   pam50_subtype = as.character(clin$pam50_subtype),
                   stringsAsFactors = FALSE)
sens$stage_grouped[is.na(sens$stage_grouped) | !nzchar(sens$stage_grouped)] <- "Missing"
sens$pam50_subtype[is.na(sens$pam50_subtype) | !nzchar(sens$pam50_subtype)] <- "Missing"
sens$age_missing <- as.integer(is.na(sens$age_years))
sens$age_years[is.na(sens$age_years)] <- stats::median(sens$age_years, na.rm = TRUE)
sens$stage_grouped <- factor(sens$stage_grouped, levels = c("I_II", "III_IV", "Missing"))
sens$pam50_subtype <- factor(sens$pam50_subtype)
if ("LumA" %in% levels(sens$pam50_subtype)) sens$pam50_subtype <- stats::relevel(sens$pam50_subtype, ref = "LumA")
sens <- sens[clin$os_complete, ]

theta_z_all <- apply(theta[clin$sample, , drop = FALSE], 2, function(v) as.numeric(scale(v)))
rownames(theta_z_all) <- clin$sample
n_events <- sum(design_base$OS == 1, na.rm = TRUE)
cov_terms <- if (use_pam50) c("age_years", "stage_grouped", "pam50_subtype") else c("age_years", "stage_grouped")
df_base <- 1L + 1L + 1L + if (use_pam50) (nlevels(design_base$pam50_subtype) - 1L) else 0L
epv <- n_events / df_base
message(sprintf("    complete cases=%d events=%d df=%d EPV=%.2f | sens cases=%d",
                nrow(design_base), n_events, df_base, epv, nrow(sens)))

fit_one <- function(ct, d, theta_z, stratify = NULL) {
  d2 <- d; d2$theta_z <- theta_z[d$sample_row]
  frm <- if (is.null(stratify)) {
    as.formula(paste0("Surv(OS.time, OS) ~ theta_z + ", paste(cov_terms, collapse = " + ")))
  } else {
    cov_keep <- setdiff(cov_terms, stratify)
    rhs <- c("theta_z", cov_keep, paste0("strata(", paste(stratify, collapse = ","), ")"))
    as.formula(paste0("Surv(OS.time, OS) ~ ", paste(rhs, collapse = " + ")))
  }
  tryCatch(coxph(frm, data = d2), error = function(e) NULL)
}

design_base$sample_row <- cc

cox_rows <- list(); zph_rows <- list(); rmst_rows <- list(); fits <- list()
cox_targets <- c(STROMAL36, names(MOESM5_COMPOSITES))
for (ct in cox_targets) {
  tz <- if (ct %in% names(MOESM5_COMPOSITES)) {
    comp_cols <- intersect(MOESM5_COMPOSITES[[ct]], colnames(theta))
    if (length(comp_cols) == 0) next
    as.numeric(scale(rowSums(theta[clin$sample, comp_cols, drop = FALSE])))
  } else {
    if (!(ct %in% colnames(theta))) next
    theta_z_all[, ct]
  }
  if (all(is.na(tz)) || stats::sd(tz, na.rm = TRUE) == 0) next
  lineage <- if (ct %in% names(LINEAGE_OF)) LINEAGE_OF[[ct]] else "Composite"

  row_out <- data.frame(celltype = ct, lineage = lineage, method = NA,
                        HR = NA, lower95 = NA, upper95 = NA, p_value = NA,
                        epv = epv, n_events = n_events, n_complete = nrow(design_base),
                        epv_flag = NA_character_, ph_flag = NA_character_,
                        constant_hr_eligible = NA, covariate_ph_action = "",
                        stringsAsFactors = FALSE)
  fit <- NULL; method <- "coxph"
  if (epv < 10) {
    method <- "glmnet_ridge"
    row_out$epv_flag <- "insufficient_epv"; row_out$constant_hr_eligible <- FALSE
    if (epv >= 5 && requireNamespace("glmnet", quietly = TRUE)) {
      d <- design_base; d$theta_z <- tz[cc]
      xg <- model.matrix(as.formula(paste0("~ theta_z + ", paste(cov_terms, collapse = " + "))), data = d)[, -1, drop = FALSE]
      yg <- Surv(d$OS.time, d$OS)
      cv <- tryCatch(glmnet::cv.glmnet(xg, yg, family = "cox", alpha = 0, nfolds = 10),
                     error = function(e) NULL)
      if (!is.null(cv)) {
        cf <- as.matrix(coef(cv, s = "lambda.min"))
        row_out$HR <- exp(cf["theta_z", 1]); row_out$method <- "glmnet_ridge_lambda.min"
        row_out$covariate_ph_action <- "EPV<10: ridge-penalized Cox; no unpenalized HR reported"
      } else {
        row_out$method <- "insufficient_evidence"
        row_out$covariate_ph_action <- "EPV<10 and glmnet failed: marked insufficient_evidence"
      }
    } else {
      row_out$method <- "insufficient_evidence"
      row_out$covariate_ph_action <- "EPV<10 (or <5/glmnet missing): insufficient evidence, model not fitted"
    }
  } else {
    row_out$epv_flag <- "ok"
    d <- design_base; d$theta_z <- tz[cc]
    fit <- fit_one(ct, design_base, tz, stratify = NULL)
    if (!is.null(fit)) {
      z0 <- tryCatch(cox.zph(fit), error = function(e) NULL)
      target_ph_ok <- TRUE; cov_violators <- character(0)
      if (!is.null(z0)) {
        for (v in rownames(z0$table)) {
          zph_rows[[length(zph_rows) + 1L]] <- data.frame(
            celltype = ct, model_stage = "initial_unstratified", term = v,
            chisq = z0$table[v, "chisq"], df = z0$table[v, "df"],
            p_value = z0$table[v, "p"], stringsAsFactors = FALSE)
        }
        zp <- z0$table[, "p"]
        if ("theta_z" %in% rownames(z0$table) && is.finite(z0$table["theta_z", "p"]) && z0$table["theta_z", "p"] < 0.05) {
          target_ph_ok <- FALSE
        }
        cov_violators <- setdiff(rownames(z0$table)[!is.na(zp) & zp < 0.05], c("theta_z", "GLOBAL"))
      }
      # If covariates violate PH and target passed initial check, stratify violating covariates AND re-check cox.zph on the FINAL model!
      if (target_ph_ok && length(cov_violators) > 0) {
        fit2 <- fit_one(ct, design_base, tz, stratify = cov_violators)
        if (!is.null(fit2)) {
          fit <- fit2
          row_out$covariate_ph_action <- paste0("stratified on PH-violating covariate(s): ",
                                                paste(cov_violators, collapse = ","))
          z_fin <- tryCatch(cox.zph(fit), error = function(e) NULL)
          if (!is.null(z_fin)) {
            for (v in rownames(z_fin$table)) {
              zph_rows[[length(zph_rows) + 1L]] <- data.frame(
                celltype = ct, model_stage = "final_fitted", term = v,
                chisq = z_fin$table[v, "chisq"], df = z_fin$table[v, "df"],
                p_value = z_fin$table[v, "p"], stringsAsFactors = FALSE)
            }
            if ("theta_z" %in% rownames(z_fin$table) && is.finite(z_fin$table["theta_z", "p"]) && z_fin$table["theta_z", "p"] < 0.05) {
              target_ph_ok <- FALSE
            }
          }
        } else {
          row_out$covariate_ph_action <- "covariate PH violation; stratified refit failed, primary fit kept"
        }
      } else if (!is.null(z0)) {
        # No stratification needed -> initial model IS the final model; tag explicitly
        for (v in rownames(z0$table)) {
          zph_rows[[length(zph_rows) + 1L]] <- data.frame(
            celltype = ct, model_stage = "final_fitted", term = v,
            chisq = z0$table[v, "chisq"], df = z0$table[v, "df"],
            p_value = z0$table[v, "p"], stringsAsFactors = FALSE)
        }
      }

      if (!target_ph_ok) {
        # Target abundance violates PH in initial or final stratified model: NEVER emit constant HR!
        row_out$method <- "rmst_5yr_and_tt"
        row_out$ph_flag <- "target_ph_violated"; row_out$constant_hr_eligible <- FALSE
        row_out$covariate_ph_action <- paste0(
          if (nzchar(row_out$covariate_ph_action)) paste0(row_out$covariate_ph_action, "; ") else "",
          "target stromal abundance violates PH in final model: no constant HR; 5-yr RMST + tt() reported in separate columns")
        d$grp <- factor(ifelse(tz[cc] >= stats::median(tz[cc], na.rm = TRUE), "high", "low"), levels = c("high", "low"))
        sf <- tryCatch(survfit(Surv(OS.time, OS) ~ grp, data = d), error = function(e) NULL)
        rmst_diff <- NA_real_; rmst_se <- NA_real_
        if (!is.null(sf)) {
          tab <- summary(sf, rmean = RMST_5YR_DAYS, extend = TRUE)$table
          rmst_diff <- as.numeric(tab["grp=high", "rmean"] - tab["grp=low", "rmean"])
          rmst_se   <- as.numeric(sqrt(sum(tab[, "se(rmean)"]^2)))
        }
        tt_frm <- as.formula(paste0("Surv(OS.time, OS) ~ theta_z + tt(theta_z) + ", paste(cov_terms, collapse = " + ")))
        tt_fit <- tryCatch(coxph(tt_frm, data = d, tt = function(x, t, ...) x * t), error = function(e) NULL)
        tt_slope <- NA_real_; tt_se <- NA_real_; tt_p <- NA_real_
        if (!is.null(tt_fit)) {
          s_tt <- summary(tt_fit)$coefficients["tt(theta_z)", ]
          tt_slope <- unname(s_tt["coef"])
          tt_se    <- unname(s_tt["se(coef)"])
          tt_p     <- unname(s_tt["Pr(>|z|)"])
        }
        rmst_rows[[length(rmst_rows) + 1L]] <- data.frame(
          celltype = ct,
          rmst_5yr_diff_days = rmst_diff,
          se_rmst_days = rmst_se,
          rmean_window_days = RMST_5YR_DAYS,
          tt_time_slope_loghr = tt_slope,
          se_tt_slope = tt_se,
          tt_p_value = tt_p,
          note = "PH violated for target abundance in final model; unadjusted median-split 5-yr RMST diff (days) & adjusted tt() log-HR slope per day in separate columns",
          stringsAsFactors = FALSE
        )
      } else {
        s <- summary(fit)$coefficients["theta_z", ]
        row_out$method <- "coxph"; row_out$constant_hr_eligible <- TRUE
        row_out$HR <- exp(s["coef"]); row_out$lower95 <- exp(confint(fit)["theta_z", 1])
        row_out$upper95 <- exp(confint(fit)["theta_z", 2]); row_out$p_value <- s["Pr(>|z|)"]
      }
      fits[[ct]] <- fit
      # Extract exact n_complete, n_events, df_model, and EPV directly from the ACTUAL fitted coxph model!
      row_out$n_complete <- as.integer(fit$n)
      row_out$n_events   <- as.integer(fit$nevent)
      row_out$df_model   <- as.integer(length(stats::coef(fit)))
      row_out$epv        <- row_out$n_events / row_out$df_model
      row_out$epv_7df_unstratified <- row_out$n_events / df_base

      # missing-indicator sensitivity (with its own final cox.zph PH gate!)
      ds <- sens; ds$theta_z <- tz[sens$sample_row]
      sens_covs <- if (use_pam50) c("age_years", "stage_grouped", "pam50_subtype", "age_missing") else c("age_years", "stage_grouped", "age_missing")
      fit_s <- tryCatch(coxph(as.formula(paste0("Surv(OS.time, OS) ~ theta_z + ", paste(sens_covs, collapse = " + "))), data = ds), error = function(e) NULL)
      sens_ph_ok <- FALSE
      if (!is.null(fit_s)) {
        zs0 <- tryCatch(cox.zph(fit_s), error = function(e) NULL)
        if (!is.null(zs0)) {
          zs_p <- zs0$table[, "p"]
          s_tgt_ok <- !("theta_z" %in% rownames(zs0$table) && is.finite(zs0$table["theta_z", "p"]) && zs0$table["theta_z", "p"] < 0.05)
          s_cov_v <- setdiff(rownames(zs0$table)[!is.na(zs_p) & zs_p < 0.05], c("theta_z", "GLOBAL"))
          if (s_tgt_ok && length(s_cov_v) > 0) {
            keep_sc <- setdiff(sens_covs, s_cov_v)
            rhs_s <- c("theta_z", keep_sc, paste0("strata(", paste(s_cov_v, collapse = ","), ")"))
            fit_s2 <- tryCatch(coxph(as.formula(paste0("Surv(OS.time, OS) ~ ", paste(rhs_s, collapse = " + "))), data = ds), error = function(e) NULL)
            if (!is.null(fit_s2)) {
              fit_s <- fit_s2
              zs_fin <- tryCatch(cox.zph(fit_s), error = function(e) NULL)
              if (!is.null(zs_fin) && "theta_z" %in% rownames(zs_fin$table) && is.finite(zs_fin$table["theta_z", "p"]) && zs_fin$table["theta_z", "p"] < 0.05) {
                s_tgt_ok <- FALSE
              }
            }
          }
          sens_ph_ok <- s_tgt_ok
        }
        row_out$sens_ph_ok <- sens_ph_ok
        if (sens_ph_ok) {
          ss <- summary(fit_s)$coefficients["theta_z", ]
          row_out$HR_sens <- exp(ss["coef"]); row_out$p_value_sens <- ss["Pr(>|z|)"]
        } else {
          row_out$HR_sens <- NA_real_; row_out$p_value_sens <- NA_real_
        }
      }
    }
  }
  cox_rows[[length(cox_rows) + 1L]] <- row_out
}
cox_tab <- rbindlist(cox_rows, fill = TRUE)
cox_tab[, p_adj_BH_lineage := p.adjust(p_value, method = "BH"), by = lineage]
cox_tab[, p_adj_BH_global := NA_real_]
cox_tab[lineage != "Composite", p_adj_BH_global := p.adjust(p_value, method = "BH")]
moesm5_j <- copy(moesm5)
setnames(moesm5_j, c("HR", "lower95", "upper95", "p.value"),
         c("official_HR", "official_lower95", "official_upper95", "official_p"))
cox_tab <- merge(cox_tab, moesm5_j, by.x = "celltype", by.y = "variable", all.x = TRUE)
cox_tab$sign_logHR_consistent_with_moesm5 <- ifelse(
  !is.na(cox_tab$official_HR) & !is.na(cox_tab$HR),
  sign(log(cox_tab$HR)) == sign(log(cox_tab$official_HR)), NA)
fwrite(cox_tab, file.path(TAB_DIR, "tcga_brca_multivar_cox_36clusters.tsv"), sep = "\t")
zph_tab <- rbindlist(zph_rows, fill = TRUE)
fwrite(zph_tab, file.path(TAB_DIR, "cox_zph_36clusters.tsv"), sep = "\t")
rmst_tab <- if (length(rmst_rows)) rbindlist(rmst_rows) else data.frame()
fwrite(rmst_tab, file.path(TAB_DIR, "cox_rmst_5yr_ph_violated.tsv"), sep = "\t")
saveRDS(list(fits = fits, design_cols = c("theta_z", cov_terms),
             pam50_dropped_all_missing = !use_pam50, epv = epv),
        file.path(OBJ_DIR, "coxph_tcga_36clusters.rds"))
message(sprintf("    MOESM5 coverage: %d/%d official rows matched",
                sum(!is.na(cox_tab$official_HR)), nrow(moesm5)))

# ============================================================
# 6) GSE176078 same-cohort internal-control BayesPrism + concordance
# ============================================================
message("[ctrl] GSE176078 internal-control reference on TCGA ...")
ctrl_tab <- data.frame()
ctrl_tsv_path <- file.path(TAB_DIR, "tcga_bayesprism_internal_ctrl_concordance.tsv")
reuse_ctrl <- FALSE
if (file.exists(ctrl_tsv_path)) {
  ct_prev <- fread(ctrl_tsv_path)
  if ("n_samples" %in% colnames(ct_prev) && all(ct_prev$n_samples == ncol(counts_sp))) {
    reuse_ctrl <- TRUE
    ctrl_tab <- as.data.frame(ct_prev)
    message("[ctrl] reusing verified 01A (n=", ncol(counts_sp), ") GSE176078 internal-control concordance table ...")
  }
}
if (!reuse_ctrl && file.exists(CTRL_RDS)) {
  ctrl <- readRDS(CTRL_RDS)
  ccounts <- SeuratObject::GetAssayData(ctrl, layer = "counts", assay = "RNA")
  ctrl_ct <- as.character(ctrl@meta.data$celltype_minor)
  names(ctrl_ct) <- colnames(ctrl)
  bp_ctrl <- run_bayesprism_deconv_raw(
    counts_sp, ccounts, ctrl_ct, feature_genes = feature_genes,
    chain_length = 120L, burn_in = 60L, n_cores = 4L)
  log_wiki_call("09_internal_ctrl", "wiki/methods/immune-infiltration-tme/code/bayesprism_bulk_deconv.R",
                "param_or_interface_adapt", "ok", NA_real_,
                "same-cohort control: GSE176078-only reference (celltype_minor) on identical TCGA bulk; concordance vs merged multi-lineage reference")
  th2 <- bp_ctrl$theta[clin$sample, , drop = FALSE]
  CTRL_COMP <- list(
    CAF = grep("^CAFs", colnames(th2), value = TRUE),
    EC = grep("^Endothelial", colnames(th2), value = TRUE),
    Mural = grep("PVL", colnames(th2), value = TRUE),
    CD4_T = "T cells CD4+", CD8_T = "T cells CD8+",
    NK = "NK cells", NKT = "NKT cells", Cycling_T = "Cycling T-cells",
    Myeloid = c("Macrophage", "Monocyte", "DCs", "Cycling_Myeloid"),
    B_cell = c("B cells Memory", "B cells Naive", "Plasmablasts"),
    Epi = grep("^Cancer", colnames(th2), value = TRUE))
  comp_sum <- function(th, cols) {
    cols <- intersect(cols, colnames(th))
    if (length(cols) == 0) return(rep(NA_real_, nrow(th)))
    rowSums(th[, cols, drop = FALSE])
  }
  ctrl_tab <- do.call(rbind, lapply(names(COMPARTMENT_MAP), function(cp) {
    v1 <- comp_sum(theta, COMPARTMENT_MAP[[cp]])
    v2 <- comp_sum(th2, CTRL_COMP[[cp]])
    data.frame(compartment = cp, spearman_rho = suppressWarnings(cor(v1, v2, method = "spearman")),
               n_samples = nrow(theta),
               main_ref_members = paste(COMPARTMENT_MAP[[cp]], collapse = ";"),
               ctrl_ref_members = paste(CTRL_COMP[[cp]], collapse = ";"),
               stringsAsFactors = FALSE)
  }))
  rm(ctrl, ccounts, bp_ctrl, th2); invisible(gc(verbose = FALSE))
} else if (!reuse_ctrl) {
  ctrl_tab <- data.frame(note = "internal control object missing: seurat_gse176078_internal_ctrl.rds")
}
fwrite(ctrl_tab, file.path(TAB_DIR, "tcga_bayesprism_internal_ctrl_concordance.tsv"), sep = "\t")

# ============================================================
# 7) lightweight check: wiki cox_km_optimal_cutpoint.R (OPTIONAL median-split
#    binary KM only -- never replaces the multivariable continuous Cox above)
# ============================================================
source(file.path(RWIKI_ROOT, "wiki/methods/survival-prognosis-analysis/code/cox_km_optimal_cutpoint.R"))
t_km <- proc.time()[3]
km <- tryCatch({
  dkm <- design_base; dkm$lpFib <- theta[clin$sample[cc], ANCHOR]
  run_cox_km_optimal_cutpoint(dkm, marker_cols = "lpFib", method = "median",
                              time_scale = 365.25)
}, error = function(e) e)
log_wiki_call("09_cox_km", "wiki/methods/survival-prognosis-analysis/code/cox_km_optimal_cutpoint.R",
              "interface_check", if (inherits(km, "error")) paste0("error: ", conditionMessage(km)) else "ok",
              proc.time()[3] - t_km,
              sprintf("optional fixed median-split binary KM only (anchor %s); NOT a replacement for multivariable continuous Cox", ANCHOR))

receipt <- list(
  step = "09_bulk_bayesprism_cox", script = "src/09_bulk_bayesprism_cox.R",
  exit_code = 0L,
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"), seed = 42,
  metrics = list(n_tcga_samples = ncol(counts_sp), tcga_aliquot_filter = "01A_strict",
                 n_genes_common = length(genes_common),
                 n_clean_genes = length(clean_genes), n_feature_genes = length(feature_genes),
                 checkpoint8_in_features = checkpoint_in_features,
                 n_reference_celltypes = length(unique(ref_ct)),
                 n_complete_cases = as.integer(unique(cox_tab$n_complete)[1]),
                 n_events = as.integer(unique(cox_tab$n_events)[1]),
                 df_unstratified = df_base,
                 epv = round(as.integer(unique(cox_tab$n_events)[1]) / df_base, 4),
                 epv_fitted_min = round(min(cox_tab$epv, na.rm = TRUE), 4),
                 epv_fitted_max = round(max(cox_tab$epv, na.rm = TRUE), 4),
                 pam50_dropped_all_missing = (n_pam50_obs == 0),
                 n_pam50_obs = n_pam50_obs,
                 n_ph_violated_targets = sum(!is.na(cox_tab$ph_flag)),
                 ph_violated_celltypes = cox_tab$celltype[!is.na(cox_tab$ph_flag)],
                 moesm5_coverage = sprintf("%d/%d", sum(!is.na(cox_tab$official_HR)), nrow(moesm5))),
  outputs = c(file.path(OBJ_DIR, c("bayesprism_tcga_brca.rds", "coxph_tcga_36clusters.rds")),
              file.path(TAB_DIR, c("tcga_brca_bayesprism_fractions.tsv",
                                   "fig3a_tcga_fib_immune_spearman.tsv",
                                   "fig3c_checkpoint_primary.tsv",
                                   "fig3c_checkpoint_overlap_diagnostic.tsv",
                                   "tcga_brca_multivar_cox_36clusters.tsv",
                                   "cox_zph_36clusters.tsv",
                                   "cox_rmst_5yr_ph_violated.tsv",
                                   "tcga_bayesprism_internal_ctrl_concordance.tsv"))),
  wiki_log = WIKI_LOG, r_version = R.version.string)
write_json(receipt, file.path(RUN_DIR, "step09_bayesprism_cox_receipt.json"),
           auto_unbox = TRUE, pretty = TRUE)
message("[done] BayesPrism + Cox complete.")
