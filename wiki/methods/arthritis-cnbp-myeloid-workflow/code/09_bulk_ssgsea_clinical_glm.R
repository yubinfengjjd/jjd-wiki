#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 09: Bulk Transcriptomic ssGSEA (GSVA), Clinical Correlations
# (Spearman + BH FDR), Age/Sex-Adjusted Multivariable Linear Regression Forest Plots (lm),
# and PB Bulk Logistic Regression (glm binomial) Disease Risk Gene Overlap (UpSet).
# Outputs for: Fig 6A-C/E-F, 7M-N, S5E-F, S9A, S12G-K.
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(GSVA)
  library(GEOquery)
  library(org.Hs.eg.db)
  library(AnnotationDbi)
  library(dplyr)
  library(broom)
  library(jsonlite)
})

set.seed(42)
t0 <- Sys.time()
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
bulk_dir <- file.path(base_dir, "data_small", "bulk")
s2_dir <- file.path(base_dir, "runs", "step02_clustering_annotation")
out_dir <- file.path(base_dir, "runs", "step09_bulk_clinical_glm")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

sigs <- fromJSON(file.path(base_dir, "data_small", "supp_tables", "cnbp_signatures.json"))
pb_cnbp_sig <- sigs$pb_cnbp_monocyte_sig
syno_cnbp_sig <- sigs$synovium_cnbp_macrophage_sig

# Derive CD56+CD16- NK signature from Step 02 synovial NK DEGs (+ canonical markers)
nk_deg_path <- file.path(s2_dir, "synovium_nk_deg.csv")
nk_deg <- if (file.exists(nk_deg_path)) read.csv(nk_deg_path, stringsAsFactors = FALSE) else data.frame()
cd56_nk_sig <- unique(c(
  if (nrow(nk_deg) > 0) head(nk_deg$gene[nk_deg$cluster == "CD56+CD16- NK" & nk_deg$p_val < 0.05], 40) else character(0),
  "NCAM1", "GZMK", "XCL1", "XCL2", "KLRC1", "CD59", "IL7R", "GNLY", "ANXA1", "SELL", "CCR7", "KLRB1", "CMC1", "COTL1"
))

run_ssgsea_safe <- function(mat, gsets) {
  mat <- as.matrix(mat)
  storage.mode(mat) <- "numeric"
  mat <- mat[apply(mat, 1, function(x) all(is.finite(x)) && sd(x) > 1e-10), , drop = FALSE]
  gsets_f <- lapply(gsets, function(g) intersect(g, rownames(mat)))
  gsets_f <- gsets_f[sapply(gsets_f, length) >= 3]
  if (exists("ssgseaParam", where = asNamespace("GSVA"), inherits = FALSE)) {
    param <- GSVA::ssgseaParam(mat, gsets_f, normalize = TRUE)
    GSVA::gsva(param, verbose = FALSE)
  } else {
    GSVA::gsva(mat, gsets_f, method = "ssgsea", kcdf = "Gaussian", abs.ranking = TRUE, verbose = FALSE)
  }
}

# Helper to concatenate ONLY sample-identifying phenotype columns (never protocol/data_processing prose!)
get_pheno_text <- function(pdata) {
  keep_cols <- grep("title|source_name|characteristics|disease|status|group", colnames(pdata), value = TRUE, ignore.case = TRUE)
  if (length(keep_cols) == 0) keep_cols <- colnames(pdata)[1:min(5, ncol(pdata))]
  apply(pdata[, keep_cols, drop = FALSE], 1, function(r) paste(as.character(r), collapse = " "))
}

# Helper to load GEO series_matrix microarray into gene-symbol matrix via GEOquery + platform annotation
load_microarray_symbols <- function(matrix_gz, gse_id) {
  gset <- getGEO(filename = matrix_gz, getGPL = TRUE, AnnotGPL = TRUE)
  expr <- Biobase::exprs(gset)
  pdata <- Biobase::pData(gset)
  fdata <- Biobase::fData(gset)
  sym_col <- intersect(c("Gene symbol", "Gene Symbol", "SYMBOL", "Symbol", "ILMN_Gene", "gene_assignment"), colnames(fdata))[1]
  syms <- if (!is.na(sym_col)) as.character(fdata[[sym_col]]) else rownames(expr)
  # Take first symbol if separated by ///
  syms <- trimws(sub("///.*", "", syms))
  keep <- nzchar(syms) & !is.na(syms) & syms != "---"
  expr <- expr[keep, , drop = FALSE]
  syms <- syms[keep]
  # Collapse duplicate symbols by mean
  df_agg <- rowsum(expr, group = syms, reorder = FALSE) / as.vector(table(syms)[unique(syms)])
  if (max(df_agg, na.rm = TRUE) > 50) df_agg <- log2(pmax(df_agg, 0) + 1)
  list(expr = df_agg, pdata = pdata)
}

counts_to_log_cpm <- function(cnt_df) {
  mat <- as.matrix(cnt_df)
  storage.mode(mat) <- "numeric"
  lib <- colSums(mat, na.rm = TRUE)
  log2(t(t(mat) / pmax(lib, 1) * 1e6) + 1)
}

target_sets <- list(
  PB_CNBP_monocyte = pb_cnbp_sig,
  Synovium_CNBP_macrophage = syno_cnbp_sig,
  CD56pos_CD16neg_NK = cd56_nk_sig
)

summary_stats <- list()

# --- 1. GSE89408 (Synovium RNA-seq: Healthy vs OA vs RA; Fig 6A & 7M) ---
cat("=== [9A] GSE89408 (Healthy / OA / RA Synovium RNA-seq) ===\n")
cnt89 <- read.csv(file.path(bulk_dir, "GSE89408_counts_sub120.csv.gz"), row.names = 1, check.names = FALSE)
expr89 <- counts_to_log_cpm(cnt89)
sc89 <- run_ssgsea_safe(expr89, target_sets)
grp89 <- sapply(colnames(sc89), function(nm) {
  low <- tolower(nm)
  if (grepl("normal", low)) "Healthy" else if (grepl("oa_|osteo", low)) "OA" else "RA"
}, USE.NAMES = FALSE)
df89 <- data.frame(sample = colnames(sc89), group = grp89,
                   CNBP_macrophage = as.numeric(sc89["Synovium_CNBP_macrophage", ]),
                   CD56pos_NK = as.numeric(sc89["CD56pos_CD16neg_NK", ]), stringsAsFactors = FALSE)
write.csv(df89, file.path(out_dir, "bulk_GSE89408_scores.csv"), row.names = FALSE)
summary_stats$GSE89408 <- list(
  n = nrow(df89),
  wilcox_OA_vs_HC = suppressWarnings(wilcox.test(CNBP_macrophage ~ group, data = df89 %>% filter(group %in% c("Healthy", "OA")))$p.value),
  wilcox_RA_vs_OA = suppressWarnings(wilcox.test(CNBP_macrophage ~ group, data = df89 %>% filter(group %in% c("OA", "RA")))$p.value)
)

# --- 2. GSE55235 (Synovium Microarray: 10 Healthy, 10 OA, 10 RA; Fig 6B & S12H) ---
cat("=== [9B] GSE55235 (Healthy / OA / RA Synovium Array) ===\n")
tryCatch({
  g55 <- load_microarray_symbols(file.path(bulk_dir, "GSE55235_series_matrix.txt.gz"), "GSE55235")
  sc55 <- run_ssgsea_safe(g55$expr, target_sets)
  pd_txt <- get_pheno_text(g55$pdata)
  grp55 <- sapply(pd_txt, function(s) {
    low <- tolower(s)
    if (grepl("rheumatoid", low)) "RA" else if (grepl("osteoarthrit", low)) "OA" else "Healthy"
  }, USE.NAMES = FALSE)
  df55 <- data.frame(sample = colnames(sc55), group = grp55,
                     CNBP_macrophage = as.numeric(sc55["Synovium_CNBP_macrophage", ]),
                     CD56pos_NK = as.numeric(sc55["CD56pos_CD16neg_NK", ]), stringsAsFactors = FALSE)
  write.csv(df55, file.path(out_dir, "bulk_GSE55235_scores.csv"), row.names = FALSE)
  summary_stats$GSE55235 <- list(n = nrow(df55), groups = as.list(table(df55$group)))
}, error = function(e) cat("  [WARN GSE55235]", conditionMessage(e), "\n"))

# --- 3. GSE82107 (Synovium Array: Healthy vs OA; Fig 6F & S12G) ---
cat("=== [9C] GSE82107 (Healthy / OA Synovium Array) ===\n")
tryCatch({
  g82 <- load_microarray_symbols(file.path(bulk_dir, "GSE82107_series_matrix.txt.gz"), "GSE82107")
  sc82 <- run_ssgsea_safe(g82$expr, target_sets)
  pd_txt <- get_pheno_text(g82$pdata)
  grp82 <- ifelse(grepl("osteoarthrit|\\boa\\b", tolower(pd_txt)), "OA", "Healthy")
  df82 <- data.frame(sample = colnames(sc82), group = grp82,
                     CNBP_macrophage = as.numeric(sc82["Synovium_CNBP_macrophage", ]),
                     CD56pos_NK = as.numeric(sc82["CD56pos_CD16neg_NK", ]), stringsAsFactors = FALSE)
  write.csv(df82, file.path(out_dir, "bulk_GSE82107_scores.csv"), row.names = FALSE)
  summary_stats$GSE82107 <- list(n = nrow(df82), p_wilcox = suppressWarnings(wilcox.test(CNBP_macrophage ~ group, data = df82)$p.value))
}, error = function(e) cat("  [WARN GSE82107]", conditionMessage(e), "\n"))

# --- 4. GSE46750 (OA Reactive vs Inflammatory; Fig 6E & S12K) ---
cat("=== [9D] GSE46750 (OA Reactive vs Inflammatory Array) ===\n")
tryCatch({
  g46 <- load_microarray_symbols(file.path(bulk_dir, "GSE46750_series_matrix.txt.gz"), "GSE46750")
  sc46 <- run_ssgsea_safe(g46$expr, target_sets)
  pd_txt <- get_pheno_text(g46$pdata)
  grp46 <- ifelse(grepl("inflammatory", tolower(pd_txt)), "Inflammatory", "Normal/reactive")
  df46 <- data.frame(sample = colnames(sc46), group = grp46,
                     CNBP_macrophage = as.numeric(sc46["Synovium_CNBP_macrophage", ]),
                     CD56pos_NK = as.numeric(sc46["CD56pos_CD16neg_NK", ]), stringsAsFactors = FALSE)
  write.csv(df46, file.path(out_dir, "bulk_GSE46750_scores.csv"), row.names = FALSE)
  summary_stats$GSE46750 <- list(n = nrow(df46), p_wilcox = suppressWarnings(wilcox.test(CNBP_macrophage ~ group, data = df46)$p.value))
}, error = function(e) cat("  [WARN GSE46750]", conditionMessage(e), "\n"))

# --- 5. GSE225731 (74 RA Synovium RNA-seq + Clinical Indicators; Fig 6C, 7N, S9A, S12I-J) ---
cat("=== [9E] GSE225731 (74 RA Clinical Correlations & Multivariable Regression) ===\n")
tryCatch({
  cnt225 <- read.delim(file.path(bulk_dir, "GSE225731_raw_counts_74RA_samples.txt.gz"), row.names = 1, check.names = FALSE)
  # Map Ensembl IDs to gene symbols if rownames start with ENSG
  if (mean(grepl("^ENSG", rownames(cnt225))) > 0.5) {
    ens <- sub("\\..*$", "", rownames(cnt225))
    syms <- AnnotationDbi::mapIds(org.Hs.eg.db, keys = ens, column = "SYMBOL", keytype = "ENSEMBL", multiVals = "first")
    keep <- !is.na(syms) & nzchar(syms)
    cnt225 <- cnt225[keep, , drop = FALSE]
    syms <- syms[keep]
    cnt225 <- rowsum(as.matrix(cnt225), group = syms, reorder = FALSE)
  }
  expr225 <- counts_to_log_cpm(cnt225)
  sc225 <- run_ssgsea_safe(expr225, target_sets)

  ph225 <- read.csv(file.path(bulk_dir, "GSE225731_pheno.csv"), stringsAsFactors = FALSE)
  # Parse key: value fields across Sample_characteristics_ch1* columns
  extract_field <- function(df, pattern) {
    char_cols <- grep("characteristics|title|description", colnames(df), value = TRUE, ignore.case = TRUE)
    sapply(seq_len(nrow(df)), function(i) {
      vals <- as.character(df[i, char_cols])
      hit <- grep(pattern, vals, value = TRUE, ignore.case = TRUE)
      if (length(hit) == 0) return(NA_character_)
      trimws(sub("^[^:]+:", "", hit[1]))
    })
  }
  ph225$TJC28 <- suppressWarnings(as.numeric(extract_field(ph225, "^tjc28(_bl)?:")))
  ph225$SJC28 <- suppressWarnings(as.numeric(extract_field(ph225, "^sjc28(_bl)?:")))
  ph225$VASM  <- suppressWarnings(as.numeric(extract_field(ph225, "^vasm(_bl)?:")))
  ph225$DAS28CRP <- suppressWarnings(as.numeric(extract_field(ph225, "^das28crp(_bl)?:")))
  ph225$age   <- suppressWarnings(as.numeric(extract_field(ph225, "^age(_start_dmard)?:")))
  ph225$sex   <- extract_field(ph225, "^sex:|^gender:")

  # Match count column names to pheno (either GSM accession or Sample_title)
  if (sum(colnames(sc225) %in% ph225$Sample_geo_accession) >= 10) {
    m_idx <- match(colnames(sc225), ph225$Sample_geo_accession)
  } else {
    m_idx <- match(colnames(sc225), ph225$Sample_title)
    if (sum(!is.na(m_idx)) < 10) {
      m_idx <- sapply(colnames(sc225), function(cn) {
        w <- grep(cn, apply(ph225, 1, paste, collapse = " "), fixed = TRUE)
        if (length(w) > 0) w[1] else NA_integer_
      })
    }
  }
  df225 <- data.frame(
    sample = colnames(sc225),
    CNBP_macrophage = as.numeric(sc225["Synovium_CNBP_macrophage", ]),
    CD56pos_NK = as.numeric(sc225["CD56pos_CD16neg_NK", ]),
    TJC28 = ph225$TJC28[m_idx],
    SJC28 = ph225$SJC28[m_idx],
    VASM = ph225$VASM[m_idx],
    DAS28CRP = ph225$DAS28CRP[m_idx],
    age = ph225$age[m_idx],
    sex = ph225$sex[m_idx],
    stringsAsFactors = FALSE
  )
  write.csv(df225, file.path(out_dir, "bulk_GSE225731_clinical.csv"), row.names = FALSE)

  # Spearman correlations + Age/Sex-adjusted Multivariable LM Forest table (Fig 6C, 7N, S9A, S12I-J)
  cor_rows <- list()
  lm_rows <- list()
  for (ind in c("TJC28", "SJC28", "VASM", "DAS28CRP")) {
    sub_c <- df225 %>% filter(is.finite(.data[[ind]]), is.finite(CNBP_macrophage))
    if (nrow(sub_c) >= 10) {
      ct_m <- suppressWarnings(cor.test(sub_c$CNBP_macrophage, sub_c[[ind]], method = "spearman"))
      ct_n <- suppressWarnings(cor.test(sub_c$CD56pos_NK, sub_c[[ind]], method = "spearman"))
      cor_rows[[paste0("CNBP_", ind)]] <- data.frame(signature = "CNBP+ macrophage", indicator = ind, n = nrow(sub_c),
                                                     rho = as.numeric(ct_m$estimate), p_value = ct_m$p.value)
      cor_rows[[paste0("NK_", ind)]] <- data.frame(signature = "CD56+CD16- NK", indicator = ind, n = nrow(sub_c),
                                                   rho = as.numeric(ct_n$estimate), p_value = ct_n$p.value)
      sub_lm <- sub_c %>% filter(is.finite(age), !is.na(sex))
      if (nrow(sub_lm) >= 15 && length(unique(sub_lm$sex)) >= 2) {
        fit <- lm(stats::as.formula(paste(ind, "~ CNBP_macrophage + age + sex")), data = sub_lm)
      } else {
        fit <- lm(stats::as.formula(paste(ind, "~ CNBP_macrophage")), data = sub_c)
      }
      td <- broom::tidy(fit, conf.int = TRUE) %>% filter(term == "CNBP_macrophage") %>% mutate(outcome = ind, n = stats::nobs(fit))
      lm_rows[[ind]] <- td
    }
  }
  cor_df <- bind_rows(cor_rows) %>% group_by(signature) %>% mutate(fdr = p.adjust(p_value, method = "BH")) %>% ungroup()
  lm_df <- bind_rows(lm_rows) %>% mutate(fdr = p.adjust(p.value, method = "BH"))
  write.csv(cor_df, file.path(out_dir, "bulk_GSE225731_spearman.csv"), row.names = FALSE)
  write.csv(lm_df, file.path(out_dir, "bulk_GSE225731_multivariable_lm.csv"), row.names = FALSE)
  summary_stats$GSE225731 <- list(n_samples = nrow(df225), n_clinical_matched = sum(is.finite(df225$DAS28CRP)))
}, error = function(e) cat("  [WARN GSE225731]", conditionMessage(e), "\n"))

# --- 6. PB Bulk Cohorts (GSE93272, GSE25101, GSE15573, GSE117769) for Fig S5E & S5F Risk Gene UpSet ---
cat("=== [9F] PB Bulk Cohorts & GLM Binomial Risk Genes (Fig S5E-F) ===\n")
risk_gene_lists <- list()
run_pb_glm_cohort <- function(expr_mat, is_disease, cohort_name) {
  inter <- intersect(pb_cnbp_sig, rownames(expr_mat))
  risk_g <- character(0)
  for (g in inter) {
    v <- as.numeric(expr_mat[g, ])
    if (sd(v, na.rm = TRUE) <= 1e-8) next
    fit <- tryCatch(suppressWarnings(glm(is_disease ~ v, family = binomial)), error = function(e) NULL)
    if (!is.null(fit)) {
      co <- summary(fit)$coefficients
      if (nrow(co) >= 2 && is.finite(co[2, 4]) && co[2, 4] < 0.05 && co[2, 1] > 0) {
        risk_g <- c(risk_g, g)
      }
    }
  }
  cat(sprintf("  [GLM %s] %d / %d PB CNBP+ sig genes with OR>1 & p<0.05\n", cohort_name, length(risk_g), length(inter)))
  risk_g
}

# GSE93272 (RA vs Healthy whole blood, Fig S5E + S5F)
tryCatch({
  g93 <- load_microarray_symbols(file.path(bulk_dir, "GSE93272_series_matrix.txt.gz"), "GSE93272")
  sc93 <- run_ssgsea_safe(g93$expr, list(PB_CNBP_monocyte = pb_cnbp_sig))
  pd_txt <- get_pheno_text(g93$pdata)
  grp93 <- ifelse(grepl("healthy control|disease state: healthy", tolower(pd_txt)), "Healthy", "RA")
  cat(sprintf("  [GSE93272 groups] Healthy=%d, RA=%d\n", sum(grp93 == "Healthy"), sum(grp93 == "RA")))
  df93 <- data.frame(sample = colnames(sc93), group = grp93, PB_CNBP_monocyte = as.numeric(sc93[1, ]), stringsAsFactors = FALSE)
  write.csv(df93, file.path(out_dir, "bulk_GSE93272_scores.csv"), row.names = FALSE)
  summary_stats$GSE93272 <- list(
    n = nrow(df93), n_HC = sum(grp93 == "Healthy"), n_RA = sum(grp93 == "RA"),
    p_wilcox = suppressWarnings(wilcox.test(PB_CNBP_monocyte ~ group, data = df93)$p.value)
  )
  risk_gene_lists[["GSE93272_RA"]] <- run_pb_glm_cohort(g93$expr, ifelse(grp93 == "RA", 1L, 0L), "GSE93272_RA")
}, error = function(e) cat("  [WARN GSE93272]", conditionMessage(e), "\n"))

# GSE25101 (AS vs Healthy PB)
tryCatch({
  g25 <- load_microarray_symbols(file.path(bulk_dir, "GSE25101_series_matrix.txt.gz"), "GSE25101")
  pd_txt <- get_pheno_text(g25$pdata)
  is_as <- ifelse(grepl("ankylosing|patient", tolower(pd_txt)) & !grepl("control|healthy", tolower(pd_txt)), 1L, 0L)
  cat(sprintf("  [GSE25101 groups] Healthy=%d, AS=%d\n", sum(is_as == 0L), sum(is_as == 1L)))
  if (length(unique(is_as)) == 2) risk_gene_lists[["GSE25101_AS"]] <- run_pb_glm_cohort(g25$expr, is_as, "GSE25101_AS")
}, error = function(e) cat("  [WARN GSE25101]", conditionMessage(e), "\n"))

# GSE15573 (RA vs Healthy PB)
tryCatch({
  g15 <- load_microarray_symbols(file.path(bulk_dir, "GSE15573_series_matrix.txt.gz"), "GSE15573")
  pd_txt <- get_pheno_text(g15$pdata)
  is_ra <- ifelse(grepl("rheumatoid|patient", tolower(pd_txt)) & !grepl("control|healthy", tolower(pd_txt)), 1L, 0L)
  cat(sprintf("  [GSE15573 groups] Healthy=%d, RA=%d\n", sum(is_ra == 0L), sum(is_ra == 1L)))
  if (length(unique(is_ra)) == 2) risk_gene_lists[["GSE15573_RA"]] <- run_pb_glm_cohort(g15$expr, is_ra, "GSE15573_RA")
}, error = function(e) cat("  [WARN GSE15573]", conditionMessage(e), "\n"))

# GSE117769 (AS & PsA vs Healthy PB RNA-seq)
tryCatch({
  cnt117 <- read.delim(file.path(bulk_dir, "GSE117769_ra-counts-matrix-EnsembIDs-GRCh37.p10.txt.gz"), row.names = 1, check.names = FALSE)
  ens <- sub("\\..*$", "", rownames(cnt117))
  syms <- AnnotationDbi::mapIds(org.Hs.eg.db, keys = ens, column = "SYMBOL", keytype = "ENSEMBL", multiVals = "first")
  keep <- !is.na(syms) & nzchar(syms)
  cnt117 <- rowsum(as.matrix(cnt117[keep, , drop = FALSE]), group = syms[keep], reorder = FALSE)
  expr117 <- counts_to_log_cpm(cnt117)
  ph117 <- read.csv(file.path(bulk_dir, "GSE117769_pheno.csv"), stringsAsFactors = FALSE)
  pd_txt <- get_pheno_text(ph117)
  # Match columns to pheno
  m_idx <- match(colnames(expr117), ph117$Sample_title)
  if (sum(!is.na(m_idx)) < 10) m_idx <- seq_len(min(ncol(expr117), nrow(ph117)))
  lbl <- pd_txt[m_idx]
  hc_i <- grep("healthy|control", tolower(lbl))
  as_i <- grep("ankylosing", tolower(lbl))
  psa_i <- grep("psoriatic", tolower(lbl))
  if (length(hc_i) >= 5 && length(as_i) >= 5) {
    risk_gene_lists[["GSE117769_AS"]] <- run_pb_glm_cohort(expr117[, c(hc_i, as_i)], c(rep(0L, length(hc_i)), rep(1L, length(as_i))), "GSE117769_AS")
  }
  if (length(hc_i) >= 5 && length(psa_i) >= 5) {
    risk_gene_lists[["GSE117769_PsA"]] <- run_pb_glm_cohort(expr117[, c(hc_i, psa_i)], c(rep(0L, length(hc_i)), rep(1L, length(psa_i))), "GSE117769_PsA")
  }
}, error = function(e) cat("  [WARN GSE117769]", conditionMessage(e), "\n"))

# Export binary incidence matrix for Fig S5F UpSet plot
if (length(risk_gene_lists) > 0) {
  all_rg <- sort(unique(unlist(risk_gene_lists)))
  upset_mat <- data.frame(gene = all_rg, stringsAsFactors = FALSE)
  for (cn in names(risk_gene_lists)) {
    upset_mat[[cn]] <- as.integer(all_rg %in% risk_gene_lists[[cn]])
  }
  write.csv(upset_mat, file.path(out_dir, "pb_cnbp_risk_genes_upset.csv"), row.names = FALSE)
}

receipt <- list(
  step = "09_bulk_ssgsea_clinical_glm",
  cohorts = summary_stats,
  risk_gene_counts = lapply(risk_gene_lists, length),
  elapsed_sec = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
)
write_json(receipt, file.path(out_dir, "step09_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("=== Step 09 complete in %.1fs ===\n", receipt$elapsed_sec))
