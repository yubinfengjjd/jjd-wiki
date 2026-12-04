#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "libra_singlecell_donor_boundary.R"))

expr_df <- utils::read.csv(file.path(args$example, "ptc_myeloid_libra_counts.csv"), check.names = FALSE, stringsAsFactors = FALSE)
meta_df <- utils::read.csv(file.path(args$example, "ptc_myeloid_libra_meta.csv"), stringsAsFactors = FALSE)
cts <- as.matrix(expr_df[, -1, drop = FALSE])
rownames(cts) <- as.character(expr_df$gene)
cts_sp <- Matrix::Matrix(cts, sparse = TRUE)

# Explicitly pass small-fixture min_cells=3L, min_reps=1L (production defaults stay 10L / 2L)
res <- run_libra_singlecell_donor_boundary(
  cts_sp, meta_df,
  replicate_col = "replicate",
  cell_type_col = "cell_type",
  label_col = "label",
  case_label = "LN+",
  ref_label = "LN-",
  min_cells = 3L,
  min_reps = 1L
)
pu <- res$params_used
stopifnot(
  nrow(res$de_table) >= 50L,
  isTRUE(res$donor_collinear_warning),
  identical(res$inference_scope, "descriptive_singlecell_only"),
  is.finite(res$aligned_sign_cor) && res$aligned_sign_cor > 0.5,
  all(is.finite(res$de_table$delta_pct)),
  all(is.finite(res$de_table$p_val_adj_BH)),
  isTRUE(pu$input_was_sparse),
  isTRUE(pu$sparse_preserved),
  identical(pu$min_cells, 3L),
  identical(pu$min_reps, 1L),
  nzchar(pu$libra_version),
  nzchar(pu$estimator)
)

# MAJOR regression (#4): 2 cell types with OPPOSITE expression of gene G1 (T_cell: case=1/ref=0 -> delta_pct=+1, logFC>0;
# B_cell: case=0/ref=1 -> delta_pct=-1, logFC<0) MUST NOT pool pct/sign across cell types!
set.seed(11L)
ng_m <- 20L; nc_arm <- 12L
syn_cts <- matrix(stats::rpois(ng_m * (4L * nc_arm), lambda = 3), nrow = ng_m, ncol = 4L * nc_arm,
                  dimnames = list(paste0("G", seq_len(ng_m)), paste0("MC_", seq_len(4L * nc_arm))))
# Cols 1:12 = T_cell Case, 13:24 = T_cell Ref, 25:36 = B_cell Case, 37:48 = B_cell Ref
syn_cts[1, 1:12]  <- 20L; syn_cts[1, 13:24] <- 0L
syn_cts[1, 25:36] <- 0L;  syn_cts[1, 37:48] <- 20L
syn_cts[2, 1:12]  <- 0L;  syn_cts[2, 13:24] <- 18L
syn_cts[2, 25:36] <- 18L; syn_cts[2, 37:48] <- 0L
syn_meta <- data.frame(
  cell_id = colnames(syn_cts),
  cell_type = c(rep("T_cell", 2L * nc_arm), rep("B_cell", 2L * nc_arm)),
  label = c(rep("Case", nc_arm), rep("Ref", nc_arm), rep("Case", nc_arm), rep("Ref", nc_arm)),
  replicate = rep(c("D1", "D2"), length.out = 4L * nc_arm),
  stringsAsFactors = FALSE
)
res_opp <- run_libra_singlecell_donor_boundary(
  Matrix::Matrix(syn_cts, sparse = TRUE), syn_meta,
  case_label = "Case", ref_label = "Ref", min_cells = 3L, min_reps = 2L
)
tb_opp <- res_opp$de_table
g1_t <- tb_opp[tb_opp$cell_type == "T_cell" & tb_opp$gene == "G1", , drop = FALSE]
g1_b <- tb_opp[tb_opp$cell_type == "B_cell" & tb_opp$gene == "G1", , drop = FALSE]
stopifnot(
  nrow(g1_t) == 1L, nrow(g1_b) == 1L,
  abs(g1_t$pct_case - 1.0) < 1e-12, abs(g1_t$pct_ref - 0.0) < 1e-12, abs(g1_t$delta_pct - 1.0) < 1e-12,
  abs(g1_b$pct_case - 0.0) < 1e-12, abs(g1_b$pct_ref - 1.0) < 1e-12, abs(g1_b$delta_pct - (-1.0)) < 1e-12,
  g1_t$avg_logFC > 0, g1_b$avg_logFC < 0,
  identical(res_opp$params_used$sign_alignment_scope, "per_cell_type")
)

# Skewed-expression regression: single cell type, 30 cells & 3 donors per arm, constant library size,
# skewed genes where few high-expressing cells in B vs ubiquitous low expression in A make mean(log1p(B)) < mean(log1p(A))
# while linear mean(CPM_B) > mean(CPM_A) -> avg_logFC MUST match native Seurat::FoldChange(ident.1="B", ident.2="A")!
nc_sk <- 30L
sk_genes <- paste0("SK", 1:10)
sk_cts <- matrix(0, nrow = 10L, ncol = 2L * nc_sk,
                 dimnames = list(sk_genes, c(paste0("A_", seq_len(nc_sk)), paste0("B_", seq_len(nc_sk)))))
# SK1..SK5: ubiquitous low (2 counts in all 30 A cells) vs sparse high (60 counts in 4 B cells, 0 in 26 B cells)
# -> linear mean(B)=8 > linear mean(A)=2, while mean(log1p(CPM)) in B is LOWER than in A!
for (g in 1:5) {
  sk_cts[g, 1:nc_sk] <- 2
  sk_cts[g, (nc_sk + 1L):(nc_sk + 4L)] <- 60
}
# SK6..SK9: modest filler counts; SK10: library-size balancer so every cell has identical total UMI = 1000
for (g in 6:9) sk_cts[g, ] <- 10
sk_cts[10, ] <- 1000 - colSums(sk_cts[1:9, , drop = FALSE])
stopifnot(all(colSums(sk_cts) == 1000), all(sk_cts >= 0))

sk_meta <- data.frame(
  cell_id = colnames(sk_cts),
  cell_type = rep("Epi", 2L * nc_sk),
  label = c(rep("A", nc_sk), rep("B", nc_sk)),
  replicate = c(rep(paste0("DA", 1:3), each = 10L), rep(paste0("DB", 1:3), each = 10L)),
  stringsAsFactors = FALSE
)
res_sk <- run_libra_singlecell_donor_boundary(
  Matrix::Matrix(sk_cts, sparse = TRUE), sk_meta,
  case_label = "B", ref_label = "A", min_cells = 5L, min_reps = 2L
)
# Compare directly against native Seurat::FoldChange(ident.1 = "B", ident.2 = "A")
# Note: Libra::run_de reports natural-log avg_logFC (= avg_log2FC * log(2))
srt_sk <- Seurat::CreateSeuratObject(counts = sk_cts, meta.data = data.frame(label = sk_meta$label, row.names = sk_meta$cell_id))
srt_sk <- Seurat::NormalizeData(srt_sk, verbose = FALSE)
SeuratObject::Idents(srt_sk) <- "label"
fc_native <- Seurat::FoldChange(srt_sk, ident.1 = "B", ident.2 = "A")
tb_sk <- res_sk$de_table
sk_sub <- tb_sk[tb_sk$gene %in% paste0("SK", 1:5), , drop = FALSE]
stopifnot(
  nrow(sk_sub) == 5L,
  # Verify our fixture genuinely flips log-mean diff vs linear-mean FoldChange
  all(sk_sub$empirical_diff_case_minus_ref < 0),
  all(fc_native[sk_sub$gene, "avg_log2FC"] > 0),
  # Every gene's aligned avg_logFC MUST agree in sign and natural-log value with native Seurat::FoldChange("B", "A")
  all(sign(tb_sk$avg_logFC) == sign(fc_native[tb_sk$gene, "avg_log2FC"])),
  all(abs(tb_sk$avg_logFC - fc_native[tb_sk$gene, "avg_log2FC"] * log(2)) < 1e-6),
  all(abs(tb_sk$linear_log2fc_case_vs_ref - fc_native[tb_sk$gene, "avg_log2FC"]) < 1e-6),
  all(sk_sub$avg_logFC > 0),
  identical(res_sk$params_used$sign_alignment_reference, "linear_mean_log2fc_pseudocount1")
)

# Negative guards: omitted labels, empty post-filter arm, production min_reps=2L rejecting 1-donor arm, negative sparse counts, rownames conflict
expect_error(run_libra_singlecell_donor_boundary(cts_sp, meta_df, min_cells = 3L, min_reps = 1L))
expect_error(run_libra_singlecell_donor_boundary(cts_sp, meta_df, case_label = "ABSENT_ARM", ref_label = "LN-", min_cells = 3L, min_reps = 1L))
expect_error(run_libra_singlecell_donor_boundary(cts_sp, meta_df, case_label = "LN+", ref_label = "LN-"))
cts_neg <- cts_sp; cts_neg@x[1] <- -1
expect_error(run_libra_singlecell_donor_boundary(cts_neg, meta_df, case_label = "LN+", ref_label = "LN-", min_cells = 3L, min_reps = 1L))
meta_conf <- meta_df; rownames(meta_conf) <- meta_df$cell_id; meta_conf$cell_id <- rev(meta_df$cell_id)
expect_error(run_libra_singlecell_donor_boundary(cts_sp, meta_conf, case_label = "LN+", ref_label = "LN-", min_cells = 3L, min_reps = 1L))

utils::write.csv(res$de_table, file.path(args$out, "libra_de_table.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Real pmc13788201 tumor myeloid scRNA sparse slice (%d genes x %d cells; LN+ n=%d donor vs LN- n=%d donors; explicit min_cells=3L/min_reps=1L, production defaults 10L/2L); verified sparse dgCMatrix preservation, explicit case/ref labels, post-filter empty-arm & min_reps & negative-count & key-conflict rejection, sign alignment, and complete params_used.","checks":["genes_tested=%d, aligned_sign_cor=%.4f, sign_flipped=%s","donor_collinear_warning=%s, inference_scope=%s","sparse_preserved=true, delta_pct_and_padj_BH_finite=true","missing_labels_empty_arm_neg_and_keyconflict_rejected=true","params_used_with_versions_complete=true"]}',
  nrow(cts_sp), ncol(cts_sp), res$n_donors_case, res$n_donors_ref,
  nrow(res$de_table), res$aligned_sign_cor, tolower(as.character(res$sign_flipped)),
  tolower(as.character(res$donor_collinear_warning)), res$inference_scope
), file.path(args$out, "checks.json"), useBytes = TRUE)
