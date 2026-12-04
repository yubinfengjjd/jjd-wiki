#!/usr/bin/env Rscript
args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
source(file.path(code_dir, "cellchat_seurat_inference.R"))
set.seed(42)

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

genes <- unique(c("VEGFA","KDR","FLT1","TGFB1","TGFBR1","TGFBR2","COL1A1","CD44","FN1","ITGB1","MIF","CD74","CXCR4","LGALS9","HAVCR2",
                  paste0("BG", seq_len(60))))
nc <- 60
cnt <- matrix(rpois(length(genes)*nc, lambda=1), nrow=length(genes), ncol=nc,
              dimnames=list(genes, paste0("SYN_C", seq_len(nc))))
cnt[c("VEGFA","TGFB1","COL1A1","FN1","MIF"), 1:30] <- 25L
cnt[c("KDR","FLT1","TGFBR1","TGFBR2","CD44","ITGB1","CD74","CXCR4"), 31:60] <- 25L
cnt_sp <- Matrix::Matrix(cnt, sparse=TRUE)
cd <- data.frame(cell_type = rep(c("Sender", "Receiver"), each=30), stringsAsFactors=FALSE)
legacy_categories <- c("Secreted Signaling", "ECM-Receptor", "Cell-Cell Contact")

expect_error(run_cellchat_inference(cnt_sp, cd, nboot=1L, min_cells=0L, comm_type="invalid_mode"))
expect_error(run_cellchat_inference(cnt_sp, cd, nboot=1L, min_cells=0L, db_categories=c("Secreted Signaling", "Secreted Signallng")))
expect_error(run_cellchat_inference(cnt_sp, cd, nboot=1L, min_cells=0L, species="zebrafish"))

# Negative & non-finite count matrix guards (both dense and sparse dgCMatrix)
cnt_neg_dense <- cnt; cnt_neg_dense[1, 1] <- -0.5
expect_error(run_cellchat_inference(cnt_neg_dense, cd, nboot=1L, min_cells=0L))
cnt_neg_sp <- Matrix::Matrix(cnt_neg_dense, sparse=TRUE)
expect_error(run_cellchat_inference(cnt_neg_sp, cd, nboot=1L, min_cells=0L))
cnt_na_dense <- cnt; cnt_na_dense[1, 1] <- NA_real_
expect_error(run_cellchat_inference(cnt_na_dense, cd, nboot=1L, min_cells=0L))
cnt_na_sp <- cnt_sp; cnt_na_sp@x[1] <- NA_real_
expect_error(run_cellchat_inference(cnt_na_sp, cd, nboot=1L, min_cells=0L))
cnt_inf_dense <- cnt; cnt_inf_dense[1, 1] <- Inf
expect_error(run_cellchat_inference(cnt_inf_dense, cd, nboot=1L, min_cells=0L))

r_leg <- run_cellchat_inference(
  cnt_sp, cd, nboot=10L, min_cells=5L, seed=42L,
  db_categories=legacy_categories, return_object=FALSE
)
stopifnot(is.list(r_leg), !("object" %in% names(r_leg)), is.data.frame(r_leg$edges))
params_leg <- r_leg$params_used
stopifnot(
  identical(params_leg$nboot, 10L),
  identical(params_leg$min_cells, 5L),
  identical(params_leg$db_categories, legacy_categories),
  identical(params_leg$return_object, FALSE),
  nzchar(params_leg$input_sha256),
  nzchar(params_leg$cellchat_version),
  identical(params_leg$n_cells_input, 60L),
  identical(params_leg$n_cells_retained, 60L),
  params_leg$n_edges_pre_filter >= params_leg$n_edges_post_filter
)

cd_named <- data.frame(cell_type = rep(c("Sender", "Receiver"), each=30), row.names = colnames(cnt_sp), stringsAsFactors=FALSE)
cd_shuffled <- cd_named[rev(seq_len(nrow(cd_named))), , drop = FALSE]
r_shuf <- run_cellchat_inference(
  cnt_sp, cd_shuffled, nboot=10L, min_cells=5L, seed=42L,
  db_categories=legacy_categories, return_object=FALSE
)
stopifnot(
  identical(r_shuf$edges, r_leg$edges),
  identical(r_shuf$count_matrix, r_leg$count_matrix),
  identical(r_shuf$weight_matrix, r_leg$weight_matrix),
  identical(r_shuf$params_used$input_sha256, r_leg$params_used$input_sha256)
)
cd_missing <- cd_named[-1, , drop = FALSE]
expect_error(run_cellchat_inference(cnt_sp, cd_missing, nboot=1L, min_cells=0L))
cd_dup <- data.frame(cell_id = c(colnames(cnt_sp)[1], colnames(cnt_sp)[1:(nc - 1L)]), cell_type = cd$cell_type, stringsAsFactors=FALSE)
expect_error(run_cellchat_inference(cnt_sp, cd_dup, nboot=1L, min_cells=0L))

rds_out <- file.path(output_dir, "cellchat_full_s4.rds")
r_full <- run_cellchat_inference(
  cnt_sp, cd, nboot=10L, min_cells=5L, seed=42L,
  db_categories="all", return_object=TRUE, out_rds_path=rds_out
)
stopifnot(
  isS4(r_full$object), inherits(r_full$object, "CellChat"),
  nrow(r_full$object@DB$interaction) == 3233L, !is.null(r_full$object@netP),
  file.exists(rds_out),
  isTRUE(r_full$params_used$rds_saved),
  isTRUE(r_full$params_used$rds_reload_verified),
  nzchar(r_full$params_used$rds_sha256)
)
params_full <- r_full$params_used
stopifnot(identical(params_full$db_categories, "all"), identical(params_full$return_object, TRUE))

cd3 <- data.frame(cell_type = c(rep("Sender", 30), rep("Receiver", 25), rep("Tiny", 5)), stringsAsFactors=FALSE)
r_custom <- run_cellchat_inference(
  cnt_sp, cd3, nboot=25L, min_cells=5L, seed=42L,
  db_categories=legacy_categories, return_object=TRUE,
  min_group_cells=6L, thresh_pc=0.05, thresh_fc=0.05, thresh_p=0.2,
  comm_type="triMean"
)
params_custom <- r_custom$params_used
stopifnot(
  identical(params_custom$nboot, 25L),
  identical(params_custom$thresh_pc, 0.05),
  identical(params_custom$thresh_fc, 0.05),
  identical(params_custom$thresh_p, 0.2),
  identical(params_custom$min_group_cells, 6L),
  identical(params_custom$n_cells_input, 60L),
  identical(params_custom$n_cells_retained, 55L),
  identical(params_custom$comm_type, "triMean")
)
stopifnot(!("Tiny" %in% as.character(r_custom$object@meta$group)))

if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(params_full, file.path(output_dir, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
cat("VERIFY_PASS cellchat_seurat_inference legacy_edges=", nrow(r_leg$edges), "full_db=", nrow(r_full$object@DB$interaction), "s4_ok=TRUE\n")
writeLines(
  "{\"scope\": \"Synthetic fixture regression for legacy 3-category and production all-category CellChat inference\", \"checks\": [\"legacy list without object and params_used exact\", \"input_sha256 deterministic and invariant to metadata row shuffle\", \"named metadata cell-ID alignment rejects missing/duplicate IDs\", \"dense and sparse negative/NA/Inf counts rejected before normalization\", \"full 3233-pair database with native S4 netP out_rds_path readRDS reload & rds_sha256 receipt\", \"pre/post-filter cell & edge counts and custom params recorded\", \"unknown db_categories, invalid species, and invalid comm_type stop\"]}",
  file.path(output_dir, "checks.json"),
  useBytes = TRUE
)
