#!/usr/bin/env Rscript
# Verification driver for reference-mapping / seurat-label-transfer
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "transfer.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(SeuratObject)
})

RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(42L)
ng <- 80L; n_ref <- 90L; n_qry <- 60L
genes <- paste0("G", seq_len(ng))

mk_counts <- function(nc, prefix) {
  m <- matrix(stats::rpois(ng * nc, lambda = 2), nrow = ng, ncol = nc,
              dimnames = list(genes, paste0(prefix, seq_len(nc))))
  k1 <- seq_len(nc / 3L)
  k2 <- (nc / 3L + 1L):(2L * nc / 3L)
  k3 <- (2L * nc / 3L + 1L):nc
  m[1:25, k1]  <- m[1:25, k1]  + 20L
  m[26:50, k2] <- m[26:50, k2] + 20L
  m[51:75, k3] <- m[51:75, k3] + 20L
  lbl <- c(rep("TypeA", length(k1)), rep("TypeB", length(k2)), rep("TypeC", length(k3)))
  list(counts = m, labels = lbl)
}

ref_dat <- mk_counts(n_ref, "REF_")
qry_dat <- mk_counts(n_qry, "QRY_")

ref_srt <- Seurat::CreateSeuratObject(counts = ref_dat$counts, min.cells = 0, min.features = 0)
ref_srt$cell_type <- ref_dat$labels
ref_srt <- Seurat::NormalizeData(ref_srt, verbose = FALSE)
ref_srt <- Seurat::FindVariableFeatures(ref_srt, nfeatures = ng, verbose = FALSE)
ref_srt <- Seurat::ScaleData(ref_srt, verbose = FALSE)
ref_srt <- Seurat::RunPCA(ref_srt, npcs = 15L, verbose = FALSE)

qry_srt <- Seurat::CreateSeuratObject(counts = qry_dat$counts, min.cells = 0, min.features = 0)
qry_srt <- Seurat::NormalizeData(qry_srt, verbose = FALSE)

# Explicitly pass small-fixture dims=1:10, k_score=20L, k_weight=20L (production defaults stay 1:30, 30L, 50L)
res <- run_reference_label_transfer(
  qry_srt, ref_srt,
  ref_group_col = "cell_type",
  dims = 1:10,
  k_anchor = 5L,
  k_score = 20L,
  k_weight = 20L,
  seed = 11L
)
res2 <- run_reference_label_transfer(
  qry_srt, ref_srt,
  ref_group_col = "cell_type",
  dims = 1:10,
  k_anchor = 5L,
  k_score = 20L,
  k_weight = 20L,
  seed = 11L
)
pu <- res$params_used
acc <- mean(res$table$predicted_id == qry_dat$labels)
stopifnot(
  nrow(res$table) == n_qry,
  identical(res$table$cell_id, colnames(qry_srt)),
  identical(res$table$predicted_id, res2$table$predicted_id),
  all(is.finite(res$table$max_score)),
  acc >= 0.90,
  res$anchors >= 5L,
  identical(pu$dims, 1:10),
  identical(pu$k_weight_requested, 20L),
  pu$k_weight_effective <= 20L,
  nzchar(pu$seurat_version),
  nzchar(pu$seuratobject_version),
  nzchar(pu$estimator)
)

# Negative guards: missing ref_group_col, NA label, dims overflow, non-Seurat input
expect_error(run_reference_label_transfer(qry_srt, ref_srt, ref_group_col = "ABSENT", dims = 1:10))
ref_na <- ref_srt; ref_na$cell_type[1] <- NA_character_
expect_error(run_reference_label_transfer(qry_srt, ref_na, ref_group_col = "cell_type", dims = 1:10))
expect_error(run_reference_label_transfer(qry_srt, ref_srt, ref_group_col = "cell_type", dims = 1:99))
expect_error(run_reference_label_transfer(qry_dat$counts, ref_srt, ref_group_col = "cell_type", dims = 1:10))

utils::write.csv(res$table, file.path(args$out, "label_transfer.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Synthetic 90-ref / 60-query 3-type Seurat anchor label-transfer fixture (explicit dims=1:10, k_score=20L, k_weight=20L; prod defaults=1:30, 30L, 50L); verified deterministic Seurat FindTransferAnchors + TransferData parity, >=90%% label accuracy, negative guards, and complete params_used.","checks":["n_ref=%d, n_query=%d, n_anchors=%d","transfer_accuracy=%.4f","deterministic_seed_parity=true","missing_col_na_label_dims_overflow_rejected=true","params_used_with_versions_complete=true"]}',
  n_ref, n_qry, res$anchors, acc
), file.path(args$out, "checks.json"), useBytes = TRUE)
