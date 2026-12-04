#!/usr/bin/env Rscript
# Stage 5 Wave 1 - S12 Bulk Transcriptomics Pipeline (9 accessible cohorts)
# Zero hardcoded local paths: resolves PAPER_ROOT from env var or current working directory.

suppressPackageStartupMessages({
  library(GSVA)
  library(GEOquery)
  library(readxl)
  library(jsonlite)
  library(dplyr)
  library(tidyr)
  library(broom)
  library(org.Hs.eg.db)
  library(data.table)
})

options(timeout = 600)
Sys.setenv(VROOM_CONNECTION_SIZE = 5000000L)

paper_root <- Sys.getenv("PAPER_ROOT", unset = ".")
if (!dir.exists(paper_root)) stop("PAPER_ROOT does not exist: ", paper_root)

raw_dir <- file.path(paper_root, "data_raw", "bulk")
small_dir <- file.path(paper_root, "data_small")
runs_dir <- file.path(paper_root, "runs")
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(small_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(runs_dir, recursive = TRUE, showWarnings = FALSE)

# -------------------------------------------------------------------------
# 1. Read CNBP+ signatures from Supplemental Table 5
# -------------------------------------------------------------------------
xlsx_path <- file.path(paper_root, "intake", "supp", "12967_2026_8075_MOESM2_ESM.xlsx")
if (!file.exists(xlsx_path)) stop("Missing MOESM2_ESM.xlsx at relative path: ", xlsx_path)

st5 <- read_excel(xlsx_path, sheet = "Supplemental Table 5", skip = 1)
pb_cnbp_sig <- unique(na.omit(trimws(as.character(st5[[1]]))))
pb_cnbp_sig <- pb_cnbp_sig[nzchar(pb_cnbp_sig)]
syn_cnbp_sig <- unique(na.omit(trimws(as.character(st5[[2]]))))
syn_cnbp_sig <- syn_cnbp_sig[nzchar(syn_cnbp_sig)]

# B5: Load final frozen discovery-atlas CD56+CD16- NK signature (replaces provisional list!)
nk_sig_path <- file.path(paper_root, "data_small", "s11_final_cd56_nk_signature.tsv")
if (file.exists(nk_sig_path)) {
  nk_dt <- data.table::fread(nk_sig_path)
  nk_cd56_sig <- unique(na.omit(trimws(as.character(head(nk_dt$gene, 25)))))
  nk_sig_source <- "frozen_discovery_atlas_s11_final_cd56_nk_signature"
} else {
  stop("B5 HARD BLOCK: Missing data_small/s11_final_cd56_nk_signature.tsv — run S11 before S12 Bulk!")
}

sig_list <- list(
  PB_CNBP_mono = pb_cnbp_sig,
  Syn_CNBP_mac = syn_cnbp_sig,
  CD56pos_CD16neg_NK = nk_cd56_sig
)
cat(sprintf("[S12 B5] Loaded signatures: PB_CNBP=%d, Syn_CNBP=%d, CD56pos_CD16neg_NK=%d (source=%s)\n",
            length(pb_cnbp_sig), length(syn_cnbp_sig), length(nk_cd56_sig), nk_sig_source))

# -------------------------------------------------------------------------
# 2. Mandatory GSVA v2.2 ssgseaParam Small-Matrix Algorithm Consistency Receipt
# -------------------------------------------------------------------------
manual_ssgsea_barbie2009 <- function(expr_mat, gene_set, alpha = 0.25) {
  # Explicit Barbie et al. (2009) empirical CDF weighted rank ssGSEA score (unnormalized)
  genes <- rownames(expr_mat)
  in_set <- genes %in% gene_set
  n_g <- nrow(expr_mat)
  n_in <- sum(in_set)
  n_out <- n_g - n_in
  scores <- numeric(ncol(expr_mat))
  names(scores) <- colnames(expr_mat)
  for (j in seq_len(ncol(expr_mat))) {
    ord <- order(expr_mat[, j], decreasing = TRUE)
    r <- n_g - seq_len(n_g) + 1L
    in_ord <- in_set[ord]
    w <- ifelse(in_ord, (r ^ alpha), 0)
    p_hit <- cumsum(w) / sum(w)
    p_miss <- cumsum(!in_ord) / n_out
    scores[j] <- sum(p_hit - p_miss)
  }
  scores
}

set.seed(42)
test_mat <- matrix(rnorm(500 * 12, mean = 5, sd = 2), nrow = 500, ncol = 12,
                   dimnames = list(paste0("G", seq_len(500)), paste0("S", seq_len(12))))
test_gs <- list(TestSig = paste0("G", 1:40))
# Make first 6 samples enriched for TestSig
test_mat[1:40, 1:6] <- test_mat[1:40, 1:6] + 2.5

gsva_ss_norm_true <- as.numeric(gsva(ssgseaParam(test_mat, test_gs, alpha = 0.25, normalize = TRUE), verbose = FALSE)[1, ])
gsva_ss_norm_false <- as.numeric(gsva(ssgseaParam(test_mat, test_gs, alpha = 0.25, normalize = FALSE), verbose = FALSE)[1, ])
manual_ss <- as.numeric(manual_ssgsea_barbie2009(test_mat, test_gs$TestSig, alpha = 0.25))

cor_raw <- cor(gsva_ss_norm_false, manual_ss, method = "pearson")
spearman_raw <- cor(gsva_ss_norm_false, manual_ss, method = "spearman")
max_abs_diff_raw <- max(abs(gsva_ss_norm_false - manual_ss))
cor_norm <- cor(gsva_ss_norm_true, manual_ss, method = "pearson")

consistency_receipt <- list(
  schema_version = 1L,
  gsva_version = as.character(packageVersion("GSVA")),
  test_matrix_dim = c(500L, 12L),
  seed = 42L,
  locked_method = "GSVA::gsva(ssgseaParam(expr, gs, alpha = 0.25, normalize = TRUE))",
  note = "GSVA v2.2.0 replaces deprecated gsva(..., method='ssgsea', abs.ranking=TRUE) with ssgseaParam(alpha=0.25, normalize=TRUE). Verified against explicit Barbie 2009 empirical CDF weighted rank ssGSEA formula.",
  unnormalized_vs_barbie2009 = list(
    pearson_r = round(cor_raw, 8),
    spearman_rho = round(spearman_raw, 8),
    max_abs_diff = signif(max_abs_diff_raw, 4)
  ),
  normalized_vs_barbie2009 = list(
    pearson_r = round(cor_norm, 8)
  ),
  passed = isTRUE(cor_raw > 0.9999 && cor_norm > 0.9999)
)
write_json(consistency_receipt, file.path(runs_dir, "s12_ssgsea_consistency_receipt.json"),
           auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("[S12] ssgseaParam consistency PASS=%s (r_raw=%.6f, max_diff=%.3e)\n",
            consistency_receipt$passed, cor_raw, max_abs_diff_raw))

run_ssgsea <- function(expr_mat, gs_list) {
  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "double"
  expr_mat <- expr_mat[rowSums(is.na(expr_mat)) == 0 & apply(expr_mat, 1, sd) > 0, , drop = FALSE]
  gs_use <- lapply(gs_list, function(g) intersect(g, rownames(expr_mat)))
  gs_use <- gs_use[sapply(gs_use, length) >= 3]
  if (length(gs_use) == 0) stop("No gene sets with >=3 overlapping genes")
  param <- ssgseaParam(expr_mat, gs_use, alpha = 0.25, normalize = TRUE)
  res <- gsva(param, verbose = FALSE)
  list(scores = res, overlap = sapply(gs_use, length))
}

# Helper: collapse duplicate gene symbols by mean
collapse_symbols <- function(mat, symbols) {
  keep <- !is.na(symbols) & nzchar(symbols) & !grepl("///", symbols)
  mat <- mat[keep, , drop = FALSE]
  symbols <- trimws(symbols[keep])
  dt <- as.data.table(mat)
  dt[, .SYMBOL := symbols]
  agg <- dt[, lapply(.SD, mean, na.rm = TRUE), by = .SYMBOL]
  out <- as.matrix(agg[, -1, with = FALSE])
  rownames(out) <- agg$.SYMBOL
  out
}

# Helper: counts to CPM/TPM-like log2(CPM+1) (when gene lengths absent) or direct TPM
counts_to_cpm <- function(cnt_mat) {
  lib <- colSums(cnt_mat, na.rm = TRUE)
  lib[lib == 0] <- 1
  sweep(cnt_mat, 2, lib / 1e6, "/")
}

# Helper: download GEO series matrix cleanly
fetch_gse <- function(gse_id) {
  gdir <- file.path(raw_dir, gse_id)
  dir.create(gdir, recursive = TRUE, showWarnings = FALSE)
  esets <- getGEO(gse_id, destdir = gdir, GSEMatrix = TRUE, getGPL = TRUE)
  if (is.list(esets)) esets[[1]] else esets
}

extract_symbols_from_eset <- function(eset) {
  fd <- fData(eset)
  cand_cols <- grep("gene.?symbol|symbol|gene_assignment", colnames(fd), ignore.case = TRUE, value = TRUE)
  if (length(cand_cols) > 0) {
    sym <- as.character(fd[[cand_cols[1]]])
    if (grepl("gene_assignment", cand_cols[1], ignore.case = TRUE)) {
      sym <- sapply(strsplit(sym, " // "), function(x) if (length(x) >= 2) trimws(x[2]) else NA_character_)
    } else {
      sym <- sapply(strsplit(sym, " /// |;|,"), function(x) trimws(x[1]))
    }
    return(sym)
  }
  rownames(exprs(eset))
}

# Helper: download GEO supplementary file
fetch_geo_supp <- function(gse_id, filename) {
  gdir <- file.path(raw_dir, gse_id)
  dir.create(gdir, recursive = TRUE, showWarnings = FALSE)
  dest <- file.path(gdir, filename)
  if (!file.exists(dest) || file.info(dest)$size < 100) {
    prefix <- paste0(substr(gse_id, 1, nchar(gse_id) - 3), "nnn")
    url <- sprintf("https://ftp.ncbi.nlm.nih.gov/geo/series/%s/%s/suppl/%s", prefix, gse_id, filename)
    download.file(url, destfile = dest, mode = "wb", quiet = TRUE)
  }
  dest
}

all_scores <- list()
group_wilcox_rows <- list()
spearman_rows <- list()
lm_forest_rows <- list()
lm_models_store <- list()
glm_rows <- list()
cohort_status <- list()

# -------------------------------------------------------------------------
# 3A. GSE89408 (Synovium RNA-seq: 25 Healthy, 22 OA, 152 RA -> Fig 6A, Fig 7M)
# -------------------------------------------------------------------------
tryCatch({
  cat("[S12] Processing GSE89408...\n")
  eset <- fetch_gse("GSE89408")
  pd <- pData(eset)
  cnt_file <- fetch_geo_supp("GSE89408", "GSE89408_GEO_count_matrix_rename.txt.gz")
  dt <- fread(cnt_file)
  genes <- dt[[1]]
  mat <- as.matrix(dt[, -1, with = FALSE])
  rownames(mat) <- genes
  # Match sample titles or colnames
  cnames <- colnames(mat)
  # Normalize column names to match disease labels from colnames/pData
  grp <- ifelse(grepl("normal", cnames, ignore.case = TRUE), "Healthy",
         ifelse(grepl("^OA|osteoarthritis", cnames, ignore.case = TRUE), "OA",
         ifelse(grepl("^RA|rheumatoid|early_RA|estab_RA", cnames, ignore.case = TRUE), "RA", NA_character_)))
  keep <- !is.na(grp)
  mat <- mat[, keep, drop = FALSE]
  grp <- grp[keep]
  cpm_mat <- counts_to_cpm(mat)
  ss <- run_ssgsea(cpm_mat, sig_list[c("Syn_CNBP_mac", "CD56pos_CD16neg_NK")])
  df <- data.frame(
    dataset = "GSE89408", sample_id = colnames(cpm_mat), group = grp,
    Syn_CNBP_mac = as.numeric(ss$scores["Syn_CNBP_mac", ]),
    NK_CD56_prov = as.numeric(ss$scores["CD56pos_CD16neg_NK", ]),
    stringsAsFactors = FALSE
  )
  all_scores[["GSE89408"]] <- df
  for (sig_col in c("Syn_CNBP_mac", "NK_CD56_prov")) {
    pairs <- list(c("Healthy", "OA"), c("Healthy", "RA"), c("OA", "RA"))
    pvals <- numeric(length(pairs))
    tmp <- list()
    for (k in seq_along(pairs)) {
      g1 <- df[[sig_col]][df$group == pairs[[k]][1]]
      g2 <- df[[sig_col]][df$group == pairs[[k]][2]]
      wt <- wilcox.test(g1, g2)
      pvals[k] <- wt$p.value
      tmp[[k]] <- data.frame(dataset = "GSE89408", signature = sig_col, group1 = pairs[[k]][1], group2 = pairs[[k]][2],
                             n1 = length(g1), n2 = length(g2), med1 = median(g1), med2 = median(g2),
                             test = "wilcox_unpaired", p_value = wt$p.value, stringsAsFactors = FALSE)
    }
    res_df <- bind_rows(tmp) %>% mutate(fdr_bh = p.adjust(p_value, method = "BH"))
    group_wilcox_rows[[paste0("GSE89408_", sig_col)]] <- res_df
  }
  cohort_status[["GSE89408"]] <- list(status = "ok", n_samples = nrow(df), groups = as.list(table(df$group)), overlap = as.list(ss$overlap))
}, error = function(e) {
  cat("[S12][ERROR] GSE89408:", conditionMessage(e), "\n")
  cohort_status[["GSE89408"]] <<- list(status = "error", message = conditionMessage(e))
})

# -------------------------------------------------------------------------
# 3B. GSE55235 (Synovium Array: 10 Healthy, 10 OA, 10 RA -> Fig 6B, SFig 12H)
# -------------------------------------------------------------------------
tryCatch({
  cat("[S12] Processing GSE55235...\n")
  eset <- fetch_gse("GSE55235")
  pd <- pData(eset)
  sym <- extract_symbols_from_eset(eset)
  mat <- collapse_symbols(exprs(eset), sym)
  ch <- apply(pd[, grep("characteristics|title|source_name", colnames(pd), ignore.case = TRUE), drop = FALSE], 1, paste, collapse = " | ")
  grp <- ifelse(grepl("healthy|normal|control", ch, ignore.case = TRUE), "Healthy",
         ifelse(grepl("osteoarthrit|\\bOA\\b", ch, ignore.case = TRUE), "OA",
         ifelse(grepl("rheumatoid|\\bRA\\b", ch, ignore.case = TRUE), "RA", NA_character_)))
  keep <- !is.na(grp)
  mat <- mat[, keep, drop = FALSE]; grp <- grp[keep]
  ss <- run_ssgsea(mat, sig_list[c("Syn_CNBP_mac", "CD56pos_CD16neg_NK")])
  df <- data.frame(
    dataset = "GSE55235", sample_id = colnames(mat), group = grp,
    Syn_CNBP_mac = as.numeric(ss$scores["Syn_CNBP_mac", ]),
    NK_CD56_prov = as.numeric(ss$scores["CD56pos_CD16neg_NK", ]),
    stringsAsFactors = FALSE
  )
  all_scores[["GSE55235"]] <- df
  for (sig_col in c("Syn_CNBP_mac", "NK_CD56_prov")) {
    pairs <- list(c("Healthy", "OA"), c("Healthy", "RA"), c("OA", "RA"))
    tmp <- lapply(pairs, function(pr) {
      g1 <- df[[sig_col]][df$group == pr[1]]; g2 <- df[[sig_col]][df$group == pr[2]]
      wt <- wilcox.test(g1, g2)
      data.frame(dataset = "GSE55235", signature = sig_col, group1 = pr[1], group2 = pr[2],
                 n1 = length(g1), n2 = length(g2), med1 = median(g1), med2 = median(g2),
                 test = "wilcox_unpaired", p_value = wt$p.value, stringsAsFactors = FALSE)
    })
    group_wilcox_rows[[paste0("GSE55235_", sig_col)]] <- bind_rows(tmp) %>% mutate(fdr_bh = p.adjust(p_value, method = "BH"))
  }
  cohort_status[["GSE55235"]] <- list(status = "ok", n_samples = nrow(df), groups = as.list(table(df$group)), overlap = as.list(ss$overlap))
}, error = function(e) {
  cat("[S12][ERROR] GSE55235:", conditionMessage(e), "\n")
  cohort_status[["GSE55235"]] <<- list(status = "error", message = conditionMessage(e))
})

# -------------------------------------------------------------------------
# 3C. GSE46750 (Synovium Array: 12 normal/reactive vs 12 inflammatory OA -> Fig 6E, SFig 12K + paired audit)
# -------------------------------------------------------------------------
tryCatch({
  cat("[S12] Processing GSE46750...\n")
  eset <- fetch_gse("GSE46750")
  pd <- pData(eset)
  sym <- extract_symbols_from_eset(eset)
  mat <- collapse_symbols(exprs(eset), sym)
  ch <- apply(pd[, grep("characteristics|title|source_name", colnames(pd), ignore.case = TRUE), drop = FALSE], 1, paste, collapse = " | ")
  grp <- ifelse(grepl("inflammatory", ch, ignore.case = TRUE), "Inflammatory",
         ifelse(grepl("normal|reactive", ch, ignore.case = TRUE), "Normal_Reactive", NA_character_))
  # Extract patient ID from title (e.g., "patient 1" / "P1" / number)
  pid <- sub(".*?(patient\\s*\\d+|\\bP\\d+\\b|\\b\\d+\\b).*", "\\1", as.character(pd$title), ignore.case = TRUE)
  keep <- !is.na(grp)
  mat <- mat[, keep, drop = FALSE]; grp <- grp[keep]; pid <- pid[keep]
  ss <- run_ssgsea(mat, sig_list[c("Syn_CNBP_mac", "CD56pos_CD16neg_NK")])
  df <- data.frame(
    dataset = "GSE46750", sample_id = colnames(mat), donor_id = pid, group = grp,
    Syn_CNBP_mac = as.numeric(ss$scores["Syn_CNBP_mac", ]),
    NK_CD56_prov = as.numeric(ss$scores["CD56pos_CD16neg_NK", ]),
    stringsAsFactors = FALSE
  )
  all_scores[["GSE46750"]] <- df
  # Check if 12-patient pairing holds
  tab_pair <- table(df$donor_id, df$group)
  paired_ids <- rownames(tab_pair)[rowSums(tab_pair == 1) == 2]
  for (sig_col in c("Syn_CNBP_mac", "NK_CD56_prov")) {
    g1 <- df[[sig_col]][df$group == "Normal_Reactive"]
    g2 <- df[[sig_col]][df$group == "Inflammatory"]
    wt_u <- wilcox.test(g1, g2)
    rows_tmp <- list(data.frame(dataset = "GSE46750", signature = sig_col, group1 = "Normal_Reactive", group2 = "Inflammatory",
                                n1 = length(g1), n2 = length(g2), med1 = median(g1), med2 = median(g2),
                                test = "wilcox_unpaired", p_value = wt_u$p.value, fdr_bh = wt_u$p.value, stringsAsFactors = FALSE))
    if (length(paired_ids) >= 6) {
      d_sub <- df[df$donor_id %in% paired_ids, ]
      d_w <- pivot_wider(d_sub[, c("donor_id", "group", sig_col)], names_from = group, values_from = all_of(sig_col))
      wt_p <- wilcox.test(d_w$Normal_Reactive, d_w$Inflammatory, paired = TRUE)
      rows_tmp[[2]] <- data.frame(dataset = "GSE46750", signature = sig_col, group1 = "Normal_Reactive", group2 = "Inflammatory",
                                  n1 = nrow(d_w), n2 = nrow(d_w), med1 = median(d_w$Normal_Reactive), med2 = median(d_w$Inflammatory),
                                  test = "wilcox_paired_sensitivity", p_value = wt_p$p.value, fdr_bh = wt_p$p.value, stringsAsFactors = FALSE)
    }
    group_wilcox_rows[[paste0("GSE46750_", sig_col)]] <- bind_rows(rows_tmp)
  }
  cohort_status[["GSE46750"]] <- list(status = "ok", n_samples = nrow(df), n_paired_donors = length(paired_ids),
                                      groups = as.list(table(df$group)), overlap = as.list(ss$overlap))
}, error = function(e) {
  cat("[S12][ERROR] GSE46750:", conditionMessage(e), "\n")
  cohort_status[["GSE46750"]] <<- list(status = "error", message = conditionMessage(e))
})

# -------------------------------------------------------------------------
# 3D. GSE82107 (Synovium Array: 7 Healthy, 10 OA -> Fig 6F, SFig 12G)
# -------------------------------------------------------------------------
tryCatch({
  cat("[S12] Processing GSE82107...\n")
  eset <- fetch_gse("GSE82107")
  pd <- pData(eset)
  sym <- extract_symbols_from_eset(eset)
  mat <- collapse_symbols(exprs(eset), sym)
  ch <- apply(pd[, grep("characteristics|title|source_name", colnames(pd), ignore.case = TRUE), drop = FALSE], 1, paste, collapse = " | ")
  grp <- ifelse(grepl("healthy|control|normal", ch, ignore.case = TRUE), "Healthy",
         ifelse(grepl("osteoarthritis|\\bOA\\b", ch, ignore.case = TRUE), "OA", NA_character_))
  keep <- !is.na(grp)
  mat <- mat[, keep, drop = FALSE]; grp <- grp[keep]
  ss <- run_ssgsea(mat, sig_list[c("Syn_CNBP_mac", "CD56pos_CD16neg_NK")])
  df <- data.frame(
    dataset = "GSE82107", sample_id = colnames(mat), group = grp,
    Syn_CNBP_mac = as.numeric(ss$scores["Syn_CNBP_mac", ]),
    NK_CD56_prov = as.numeric(ss$scores["CD56pos_CD16neg_NK", ]),
    stringsAsFactors = FALSE
  )
  all_scores[["GSE82107"]] <- df
  for (sig_col in c("Syn_CNBP_mac", "NK_CD56_prov")) {
    g1 <- df[[sig_col]][df$group == "Healthy"]; g2 <- df[[sig_col]][df$group == "OA"]
    wt <- wilcox.test(g1, g2)
    group_wilcox_rows[[paste0("GSE82107_", sig_col)]] <- data.frame(
      dataset = "GSE82107", signature = sig_col, group1 = "Healthy", group2 = "OA",
      n1 = length(g1), n2 = length(g2), med1 = median(g1), med2 = median(g2),
      test = "wilcox_unpaired", p_value = wt$p.value, fdr_bh = wt$p.value, stringsAsFactors = FALSE
    )
  }
  cohort_status[["GSE82107"]] <- list(status = "ok", n_samples = nrow(df), groups = as.list(table(df$group)), overlap = as.list(ss$overlap))
}, error = function(e) {
  cat("[S12][ERROR] GSE82107:", conditionMessage(e), "\n")
  cohort_status[["GSE82107"]] <<- list(status = "error", message = conditionMessage(e))
})

# -------------------------------------------------------------------------
# 3E. GSE225731 (Synovium RNA-seq: 74 RA + clinical TJC28/SJC28/VASM/DAS28CRP + age/sex -> Fig 6C, 7N, SFig 9A, 12I-J)
# -------------------------------------------------------------------------
tryCatch({
  cat("[S12] Processing GSE225731...\n")
  eset <- fetch_gse("GSE225731")
  pd <- pData(eset)
  cnt_file <- fetch_geo_supp("GSE225731", "GSE225731_raw_counts_74RA_samples.txt.gz")
  dt <- fread(cnt_file)
  genes <- dt[[1]]
  mat <- as.matrix(dt[, -1, with = FALSE])
  rownames(mat) <- genes
  # Map Ensembl IDs if rownames start with ENSG
  if (mean(grepl("^ENSG", rownames(mat))) > 0.5) {
    ens_clean <- sub("\\..*", "", rownames(mat))
    sym_map <- suppressMessages(mapIds(org.Hs.eg.db, keys = ens_clean, keytype = "ENSEMBL", column = "SYMBOL", multiVals = "first"))
    mat <- collapse_symbols(mat, unname(sym_map))
  }
  cpm_mat <- counts_to_cpm(mat)
  ss <- run_ssgsea(cpm_mat, sig_list[c("Syn_CNBP_mac", "CD56pos_CD16neg_NK")])

  # Match pData rows to matrix columns by title or description or GSM
  parse_ch_field <- function(pd_df, pattern) {
    ch_cols <- grep("characteristics_ch1", colnames(pd_df), value = TRUE)
    out <- rep(NA_character_, nrow(pd_df))
    for (col in ch_cols) {
      vals <- as.character(pd_df[[col]])
      hit <- grepl(pattern, vals, ignore.case = TRUE)
      out[hit] <- trimws(sub("^[^:]+:\\s*", "", vals[hit]))
    }
    out
  }
  pd_titles <- as.character(pd$title)
  m_idx <- match(colnames(cpm_mat), rownames(pd))
  if (all(is.na(m_idx))) m_idx <- match(colnames(cpm_mat), pd_titles)
  if (all(is.na(m_idx))) {
    # Fuzzy match sample numeric/prefix token
    m_idx <- sapply(colnames(cpm_mat), function(cn) {
      w <- grep(cn, pd_titles, fixed = TRUE)
      if (length(w) >= 1) w[1] else NA_integer_
    })
  }
  pd_ord <- pd[m_idx, , drop = FALSE]
  cli <- data.frame(
    dataset = "GSE225731",
    sample_id = colnames(cpm_mat),
    gsm_id = rownames(pd_ord),
    group = "RA",
    Syn_CNBP_mac = as.numeric(ss$scores["Syn_CNBP_mac", ]),
    NK_CD56_prov = as.numeric(ss$scores["CD56pos_CD16neg_NK", ]),
    TJC28 = suppressWarnings(as.numeric(parse_ch_field(pd_ord, "^tjc28_bl\\s*:|^tjc28\\s*:|^tender joint"))),
    SJC28 = suppressWarnings(as.numeric(parse_ch_field(pd_ord, "^sjc28_bl\\s*:|^sjc28\\s*:|^swollen joint"))),
    VASM = suppressWarnings(as.numeric(parse_ch_field(pd_ord, "^vasm_bl\\s*:|^vasm\\s*:|^vas"))),
    DAS28CRP = suppressWarnings(as.numeric(parse_ch_field(pd_ord, "^das28crp_bl\\s*:|^das28crp\\s*:|^das28"))),
    age = suppressWarnings(as.numeric(parse_ch_field(pd_ord, "^age_start_dmard\\s*:|^age\\s*:"))),
    sex = parse_ch_field(pd_ord, "^sex\\s*:|^gender\\s*:"),
    stringsAsFactors = FALSE
  )
  all_scores[["GSE225731"]] <- cli

  endpoints <- c("TJC28", "SJC28", "VASM", "DAS28CRP")
  # Spearman correlations (Fig 6C & Fig 7N / SFig 12I-J)
  for (sig_col in c("Syn_CNBP_mac", "NK_CD56_prov")) {
    sp_tmp <- lapply(endpoints, function(ep) {
      ok <- !is.na(cli[[ep]]) & !is.na(cli[[sig_col]])
      if (sum(ok) < 5) return(NULL)
      ct <- suppressWarnings(cor.test(cli[[sig_col]][ok], cli[[ep]][ok], method = "spearman"))
      data.frame(dataset = "GSE225731", signature = sig_col, endpoint = ep,
                 n = sum(ok), rho = unname(ct$estimate), p_value = ct$p.value, stringsAsFactors = FALSE)
    })
    sp_df <- bind_rows(sp_tmp)
    if (nrow(sp_df) > 0) {
      sp_df$fdr_bh <- p.adjust(sp_df$p_value, method = "BH")
      spearman_rows[[paste0("GSE225731_", sig_col)]] <- sp_df
    }
  }

  # Multivariable linear regression lm(endpoint ~ Syn_CNBP_mac + age + sex) (SFig 9A)
  lm_tmp <- list()
  for (ep in endpoints) {
    dsub <- cli %>% dplyr::select(outcome = all_of(ep), Mye_5 = Syn_CNBP_mac, age, sex) %>% dplyr::filter(!is.na(outcome), !is.na(Mye_5), !is.na(age), !is.na(sex))
    if (nrow(dsub) < 10) next
    fit <- lm(outcome ~ Mye_5 + age + sex, data = dsub)
    lm_models_store[[paste0("GSE225731_", ep)]] <- list(
      coefficients = summary(fit)$coefficients,
      confint = confint(fit),
      n = stats::nobs(fit),
      rank = fit$rank,
      r2 = summary(fit)$r.squared,
      adj_r2 = summary(fit)$adj.r.squared
    )
    td <- broom::tidy(fit, conf.int = TRUE) %>% filter(term == "Mye_5")
    res <- residuals(fit)
    shapiro_p <- if (length(res) >= 3 && length(res) <= 5000) shapiro.test(res)$p.value else NA_real_
    # Breusch-Pagan-like score test: regress squared residuals on fitted values
    bp_p <- tryCatch(summary(lm(res^2 ~ fitted(fit)))$coefficients[2, 4], error = function(e) NA_real_)
    max_cooks <- max(cooks.distance(fit), na.rm = TRUE)
    # B5: HC3 heteroscedasticity-consistent robust SE, 95% CI & p-value (mandatory for SJC28 & all SFig 9A endpoints)
    vc_hc3 <- sandwich::vcovHC(fit, type = "HC3")
    ct_hc3 <- lmtest::coeftest(fit, vcov. = vc_hc3)
    se_hc3 <- as.numeric(ct_hc3["Mye_5", 2])
    p_hc3  <- as.numeric(ct_hc3["Mye_5", 4])
    t_crit <- stats::qt(0.975, df = fit$df.residual)
    ci_lo_hc3 <- td$estimate - t_crit * se_hc3
    ci_hi_hc3 <- td$estimate + t_crit * se_hc3
    lm_tmp[[ep]] <- data.frame(
      dataset = "GSE225731", endpoint = ep, n_complete = stats::nobs(fit), model_rank = fit$rank,
      beta = td$estimate, conf_low = td$conf.low, conf_high = td$conf.high, p_value = td$p.value,
      se_hc3 = se_hc3, conf_low_hc3 = ci_lo_hc3, conf_high_hc3 = ci_hi_hc3, p_value_hc3 = p_hc3,
      r2 = summary(fit)$r.squared, adj_r2 = summary(fit)$adj.r.squared,
      shapiro_resid_p = shapiro_p, heteroscedasticity_p = bp_p, max_cooks_d = max_cooks,
      stringsAsFactors = FALSE
    )
  }
  lm_df <- bind_rows(lm_tmp)
  if (nrow(lm_df) > 0) {
    lm_df$fdr_bh <- p.adjust(lm_df$p_value, method = "BH")
    lm_forest_rows[["GSE225731"]] <- lm_df
  }
  cohort_status[["GSE225731"]] <- list(
    status = "ok", n_samples = nrow(cli), unique_gsms = length(unique(na.omit(cli$gsm_id))),
    endpoints_non_na = as.list(sapply(endpoints, function(ep) sum(!is.na(cli[[ep]])))),
    overlap = as.list(ss$overlap)
  )
}, error = function(e) {
  cat("[S12][ERROR] GSE225731:", conditionMessage(e), "\n")
  cohort_status[["GSE225731"]] <<- list(status = "error", message = conditionMessage(e))
})

# -------------------------------------------------------------------------
# 3F. PB / Whole Blood Bulk Cohorts (4 cohorts -> SFig 5E & SFig 5F binomial glm)
# -------------------------------------------------------------------------
run_pb_glm <- function(dataset_name, disease_label, mat, ctrl_idx, case_idx, sig_genes) {
  inter <- intersect(sig_genes, rownames(mat))
  y_all <- c(rep(0L, length(ctrl_idx)), rep(1L, length(case_idx)))
  sub_m <- mat[inter, c(ctrl_idx, case_idx), drop = FALSE]
  rows <- vector("list", length(inter))
  for (i in seq_along(inter)) {
    x_raw <- as.numeric(sub_m[i, ])
    ok <- is.finite(x_raw) & !is.na(y_all)
    if (sum(ok) < 6L || sd(x_raw[ok]) == 0) next
    x <- x_raw[ok]; y <- y_all[ok]
    fit <- suppressWarnings(glm(y ~ x, family = binomial()))
    # B5: Exact per-gene fitted sample counts & EPV from model.frame(fit)!
    mf_y <- stats::model.frame(fit)[[1]]
    n_fit <- length(mf_y)
    n_ctrl_fit <- sum(mf_y == 0L)
    n_case_fit <- sum(mf_y == 1L)
    epv_fit <- min(n_ctrl_fit, n_case_fit) / 1.0
    # Formal exact separation diagnostics for 1-predictor logistic regression
    x0 <- x[y == 0L]; x1 <- x[y == 1L]
    complete_sep <- (max(x0) < min(x1)) || (max(x1) < min(x0))
    quasi_sep <- (!complete_sep) && ((max(x0) <= min(x1)) || (max(x1) <= min(x0)))
    co <- summary(fit)$coefficients
    if (nrow(co) < 2) next
    est <- co[2, 1]; se <- co[2, 2]; pv <- co[2, 4]
    sep_flag <- isTRUE(complete_sep || quasi_sep || abs(est) > 15 || se > 10 || !fit$converged)
    sep_type <- if (complete_sep) "complete_separation" else if (quasi_sep) "quasi_complete_separation" else if (abs(est) > 15 || se > 10 || !fit$converged) "numerical_instability" else "none"
    rows[[i]] <- data.frame(
      dataset = dataset_name, condition = disease_label, gene = inter[i],
      n_fitted = n_fit, n_ctrl_fitted = n_ctrl_fit, n_case_fitted = n_case_fit, epv_fitted = epv_fit,
      estimate = est, se = se, p_value = pv,
      separation_type = sep_type, separation_flag = sep_flag,
      stringsAsFactors = FALSE
    )
  }
  df <- bind_rows(rows)
  if (nrow(df) > 0) {
    df$fdr_bh <- p.adjust(df$p_value, method = "BH")
    df$is_risk_p05 <- (df$estimate > 0 & df$p_value < 0.05 & !df$separation_flag)
    df$is_risk_fdr05 <- (df$estimate > 0 & df$fdr_bh < 0.05 & !df$separation_flag)
  }
  df
}

# GSE93272 (Whole blood: 43 HC, 232 RA -> SFig 5E & 5F)
tryCatch({
  cat("[S12] Processing GSE93272...\n")
  eset <- fetch_gse("GSE93272")
  pd <- pData(eset)
  sym <- extract_symbols_from_eset(eset)
  mat <- collapse_symbols(exprs(eset), sym)
  ch <- apply(pd[, grep("characteristics|title|source_name", colnames(pd), ignore.case = TRUE), drop = FALSE], 1, paste, collapse = " | ")
  grp <- ifelse(grepl("healthy|control|pHC", ch, ignore.case = TRUE), "Healthy",
         ifelse(grepl("rheumatoid|\\bRA\\b", ch, ignore.case = TRUE), "RA", NA_character_))
  keep <- !is.na(grp); mat <- mat[, keep, drop = FALSE]; grp <- grp[keep]
  ss <- run_ssgsea(mat, sig_list["PB_CNBP_mono"])
  df <- data.frame(dataset = "GSE93272", sample_id = colnames(mat), group = grp,
                   PB_CNBP_mono = as.numeric(ss$scores["PB_CNBP_mono", ]), stringsAsFactors = FALSE)
  all_scores[["GSE93272"]] <- df
  g1 <- df$PB_CNBP_mono[df$group == "Healthy"]; g2 <- df$PB_CNBP_mono[df$group == "RA"]
  wt <- wilcox.test(g1, g2)
  group_wilcox_rows[["GSE93272_PB_CNBP_mono"]] <- data.frame(
    dataset = "GSE93272", signature = "PB_CNBP_mono", group1 = "Healthy", group2 = "RA",
    n1 = length(g1), n2 = length(g2), med1 = median(g1), med2 = median(g2),
    test = "wilcox_unpaired", p_value = wt$p.value, fdr_bh = wt$p.value, stringsAsFactors = FALSE
  )
  glm_rows[["GSE93272_RA"]] <- run_pb_glm("GSE93272", "RA_WB", mat, which(grp == "Healthy"), which(grp == "RA"), pb_cnbp_sig)
  cohort_status[["GSE93272"]] <- list(status = "ok", n_samples = nrow(df), groups = as.list(table(df$group)), overlap = as.list(ss$overlap))
}, error = function(e) {
  cat("[S12][ERROR] GSE93272:", conditionMessage(e), "\n")
  cohort_status[["GSE93272"]] <<- list(status = "error", message = conditionMessage(e))
})

# GSE117769 (PB RNA-seq: 50 HC, 8 AS, 10 PsA -> SFig 5F)
tryCatch({
  cat("[S12] Processing GSE117769...\n")
  eset <- fetch_gse("GSE117769")
  pd <- pData(eset)
  cnt_file <- fetch_geo_supp("GSE117769", "GSE117769_ra-counts-matrix-EnsembIDs-GRCh37.p10.txt.gz")
  dt <- fread(cnt_file)
  genes <- sub("\\..*", "", as.character(dt[[1]]))
  mat <- as.matrix(dt[, -1, with = FALSE])
  rownames(mat) <- genes
  sym_map <- suppressMessages(mapIds(org.Hs.eg.db, keys = genes, keytype = "ENSEMBL", column = "SYMBOL", multiVals = "first"))
  mat <- collapse_symbols(mat, unname(sym_map))
  cpm_mat <- counts_to_cpm(mat)
  # Match sample titles/GSMs to disease groups
  ch <- apply(pd[, grep("characteristics|title|source_name", colnames(pd), ignore.case = TRUE), drop = FALSE], 1, paste, collapse = " | ")
  grp_pd <- ifelse(grepl("healthy|control", ch, ignore.case = TRUE), "Healthy",
            ifelse(grepl("ankylosing|\\bAS\\b", ch, ignore.case = TRUE), "AS",
            ifelse(grepl("psoriatic|\\bPsA\\b", ch, ignore.case = TRUE), "PsA", NA_character_)))
  m_idx <- match(colnames(cpm_mat), as.character(pd$title))
  if (sum(!is.na(m_idx)) < 20) m_idx <- match(colnames(cpm_mat), rownames(pd))
  if (sum(!is.na(m_idx)) < 20) {
    m_idx <- sapply(colnames(cpm_mat), function(cn) {
      w <- grep(cn, ch, fixed = TRUE)
      if (length(w) >= 1) w[1] else NA_integer_
    })
  }
  grp <- grp_pd[m_idx]
  ctrl_i <- which(grp == "Healthy"); as_i <- which(grp == "AS"); psa_i <- which(grp == "PsA")
  if (length(ctrl_i) >= 5 && length(as_i) >= 5) {
    glm_rows[["GSE117769_AS"]] <- run_pb_glm("GSE117769", "AS_PB_RNAseq", cpm_mat, ctrl_i, as_i, pb_cnbp_sig)
  }
  if (length(ctrl_i) >= 5 && length(psa_i) >= 5) {
    glm_rows[["GSE117769_PsA"]] <- run_pb_glm("GSE117769", "PsA_PB_RNAseq", cpm_mat, ctrl_i, psa_i, pb_cnbp_sig)
  }
  cohort_status[["GSE117769"]] <- list(status = "ok", n_matched = sum(!is.na(grp)), groups = as.list(table(grp)))
}, error = function(e) {
  cat("[S12][ERROR] GSE117769:", conditionMessage(e), "\n")
  cohort_status[["GSE117769"]] <<- list(status = "error", message = conditionMessage(e))
})

# GSE25101 (PB Array: 16 HC, 16 AS -> SFig 5F)
tryCatch({
  cat("[S12] Processing GSE25101...\n")
  eset <- fetch_gse("GSE25101")
  pd <- pData(eset)
  sym <- extract_symbols_from_eset(eset)
  mat <- collapse_symbols(exprs(eset), sym)
  ch <- apply(pd[, grep("characteristics|title|source_name", colnames(pd), ignore.case = TRUE), drop = FALSE], 1, paste, collapse = " | ")
  grp <- ifelse(grepl("control|healthy", ch, ignore.case = TRUE), "Healthy",
         ifelse(grepl("ankylosing|\\bAS\\b|patient", ch, ignore.case = TRUE), "AS", NA_character_))
  glm_rows[["GSE25101_AS"]] <- run_pb_glm("GSE25101", "AS_PB_Array", mat, which(grp == "Healthy"), which(grp == "AS"), pb_cnbp_sig)
  cohort_status[["GSE25101"]] <- list(status = "ok", n_samples = ncol(mat), groups = as.list(table(grp)))
}, error = function(e) {
  cat("[S12][ERROR] GSE25101:", conditionMessage(e), "\n")
  cohort_status[["GSE25101"]] <<- list(status = "error", message = conditionMessage(e))
})

# GSE15573 (PB Array: 15 HC, 18 RA -> SFig 5F)
tryCatch({
  cat("[S12] Processing GSE15573...\n")
  eset <- fetch_gse("GSE15573")
  pd <- pData(eset)
  sym <- extract_symbols_from_eset(eset)
  mat <- collapse_symbols(exprs(eset), sym)
  ch <- apply(pd[, grep("characteristics|title|source_name", colnames(pd), ignore.case = TRUE), drop = FALSE], 1, paste, collapse = " | ")
  grp <- ifelse(grepl("control|healthy", ch, ignore.case = TRUE), "Healthy",
         ifelse(grepl("rheumatoid|\\bRA\\b|patient", ch, ignore.case = TRUE), "RA", NA_character_))
  glm_rows[["GSE15573_RA"]] <- run_pb_glm("GSE15573", "RA_PB_Array", mat, which(grp == "Healthy"), which(grp == "RA"), pb_cnbp_sig)
  cohort_status[["GSE15573"]] <- list(status = "ok", n_samples = ncol(mat), groups = as.list(table(grp)))
}, error = function(e) {
  cat("[S12][ERROR] GSE15573:", conditionMessage(e), "\n")
  cohort_status[["GSE15573"]] <<- list(status = "error", message = conditionMessage(e))
})

# -------------------------------------------------------------------------
# 4. Save slimmed tables, native RDS, and JSON summary
# -------------------------------------------------------------------------
scores_df <- bind_rows(all_scores)
wilcox_df <- bind_rows(group_wilcox_rows)
spearman_df <- bind_rows(spearman_rows)
lm_df <- bind_rows(lm_forest_rows)
glm_df <- bind_rows(glm_rows)

fwrite(scores_df, file.path(small_dir, "s12_bulk_scores.tsv"), sep = "\t")
fwrite(wilcox_df, file.path(small_dir, "s12_group_wilcox.tsv"), sep = "\t")
fwrite(spearman_df, file.path(small_dir, "s12_spearman.tsv"), sep = "\t")
fwrite(lm_df, file.path(small_dir, "s12_lm_forest.tsv"), sep = "\t")
fwrite(glm_df, file.path(small_dir, "s12_glm_risk_genes.tsv"), sep = "\t")

saveRDS(list(
  signatures = sig_list,
  ssgsea_consistency = consistency_receipt,
  bulk_scores = scores_df,
  group_wilcox = wilcox_df,
  spearman = spearman_df,
  lm_forest = lm_df,
  lm_models = lm_models_store,
  glm_risk = glm_df,
  cohort_status = cohort_status
), file.path(small_dir, "bulk_lm_models.rds"))

glm_summary <- if (nrow(glm_df) > 0) {
  glm_df %>% group_by(dataset, condition, n_ctrl_fitted, n_case_fitted, epv_fitted) %>%
    summarise(n_tested = n(), n_risk_p05 = sum(is_risk_p05, na.rm = TRUE),
              n_risk_fdr05 = sum(is_risk_fdr05, na.rm = TRUE),
              n_sep_flagged = sum(separation_flag, na.rm = TRUE),
              n_complete_sep = sum(separation_type == "complete_separation", na.rm = TRUE),
              n_quasi_sep = sum(separation_type == "quasi_complete_separation", na.rm = TRUE), .groups = "drop")
} else data.frame()

summary_json <- list(
  schema_version = 1L,
  completed_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
  cohorts_attempted = 9L,
  cohorts_ok = sum(sapply(cohort_status, function(x) identical(x$status, "ok"))),
  cohort_status = cohort_status,
  ssgsea_consistency_passed = consistency_receipt$passed,
  group_wilcox_n_rows = nrow(wilcox_df),
  spearman_n_rows = nrow(spearman_df),
  lm_forest_n_rows = nrow(lm_df),
  glm_summary = glm_summary
)
write_json(summary_json, file.path(runs_dir, "s12_bulk_summary.json"), auto_unbox = TRUE, pretty = TRUE)
cat(sprintf("[S12] DONE: %d/9 cohorts OK | wilcox=%d | spearman=%d | lm=%d | glm=%d\n",
            summary_json$cohorts_ok, nrow(wilcox_df), nrow(spearman_df), nrow(lm_df), nrow(glm_df)))
