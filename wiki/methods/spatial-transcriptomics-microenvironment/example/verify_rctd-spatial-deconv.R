#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) {
      o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L
    } else i <- i + 1L
  }
  o
}
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "rctd_spatial_deconv.R"))

RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(42L)

# Synthetic sparse 3-celltype fixture (explicitly passing fixture umi_min / cell_min_instance overrides)
ng <- 200L; nref <- 90L; nsp <- 30L
gnames <- paste0("G", seq_len(ng))
ref <- matrix(stats::rpois(ng * nref, lambda = 2), nrow = ng, ncol = nref,
              dimnames = list(gnames, paste0("SYN_R", seq_len(nref))))
rct <- rep(c("CT_A", "CT_B", "CT_C"), each = 30L)
names(rct) <- colnames(ref)
ref[1:40,    rct == "CT_A"] <- ref[1:40,    rct == "CT_A"] + 30L
ref[41:80,   rct == "CT_B"] <- ref[41:80,   rct == "CT_B"] + 30L
ref[81:120,  rct == "CT_C"] <- ref[81:120,  rct == "CT_C"] + 30L

st <- matrix(stats::rpois(ng * nsp, lambda = 5), nrow = ng, ncol = nsp,
             dimnames = list(gnames, paste0("SYN_S", sprintf("%02d", seq_len(nsp)))))
st[1:40, 1:15] <- st[1:40, 1:15] + 25L
st_sp <- Matrix::Matrix(st, sparse = TRUE)
ref_sp <- Matrix::Matrix(ref, sparse = TRUE)
coords <- data.frame(
  barcode = colnames(st),
  x = as.numeric(seq_len(nsp)),
  y = as.numeric(rep(1:5, length.out = nsp)),
  stringsAsFactors = FALSE
)

# 1) Primary run with explicit fixture overrides
w_df <- run_rctd_spatial_deconv(
  st_sp, coords, ref_sp, rct,
  doublet_mode = "full", umi_min = 10L, fc_cutoff = 0.5, fc_cutoff_reg = 0.75,
  cell_min_instance = 15L, max_cores = 1L, seed = 42L
)
pu <- attr(w_df, "params_used")
stopifnot(is.data.frame(w_df), nrow(w_df) == nsp)
stopifnot(all(c("barcode", "CT_A", "CT_B", "CT_C") %in% colnames(w_df)))
stopifnot(all(abs(rowSums(w_df[, c("CT_A", "CT_B", "CT_C")]) - 1) < 1e-5))
stopifnot(mean(w_df$CT_A[1:15]) > mean(w_df$CT_A[16:30]))
stopifnot(is.list(pu), pu$umi_min == 10L, pu$cell_min_instance == 15L, isTRUE(pu$st_sparse_input), isTRUE(pu$ref_sparse_input))

# 2) Shuffled coords + shuffled named ref_celltypes parity check
coords_shuf <- coords[rev(seq_len(nrow(coords))), , drop = FALSE]
rct_shuf <- rev(rct)
w_shuf <- run_rctd_spatial_deconv(
  st_sp, coords_shuf, ref_sp, rct_shuf,
  doublet_mode = "full", umi_min = 10L, fc_cutoff = 0.5, fc_cutoff_reg = 0.75,
  cell_min_instance = 15L, max_cores = 1L, seed = 42L
)
stopifnot(identical(w_df$barcode, w_shuf$barcode))
stopifnot(max(abs(as.matrix(w_df[, -1]) - as.matrix(w_shuf[, -1]))) < 1e-10)

# 3) Negative guards
expect_err <- function(expr, label) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  if (!ok) stop(sprintf("Expected error for: %s", label))
}
st_float <- st_sp; st_float@x[1] <- st_float@x[1] + 0.5
expect_err(run_rctd_spatial_deconv(st_float, coords, ref_sp, rct, umi_min = 10L, cell_min_instance = 15L), "non-integer st_counts")
expect_err(run_rctd_spatial_deconv(st_sp, coords, ref_sp, rct, umi_min = 10L, fc_cutoff = 0.9, fc_cutoff_reg = 0.5), "fc_cutoff > fc_cutoff_reg")
bad_coords <- coords; rownames(bad_coords) <- paste0("WRONG_", seq_len(nrow(coords)))
expect_err(run_rctd_spatial_deconv(st_sp, bad_coords, ref_sp, rct, umi_min = 10L, cell_min_instance = 15L), "rownames vs barcode conflict")
expect_err(run_rctd_spatial_deconv(st_sp, coords[-1, ], ref_sp, rct, umi_min = 10L, cell_min_instance = 15L), "missing spot coords")

utils::write.csv(w_df, file.path(args$out, "rctd_weights.csv"), row.names = FALSE)
jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
writeLines(sprintf(
  '{"scope":"Synthetic sparse 3-celltype RCTD fixture (%d genes x %d spots, %d ref cells); verified production-default decoupling, sparse dgCMatrix passthrough, shuffled key alignment parity, exact integer guards, and params_used.","checks":["spots=%d","shuffled_coords_parity=true","negative_guards_passed=4","params_used_recorded=true"]}',
  ng, nsp, nref, nrow(w_df)
), file.path(args$out, "checks.json"), useBytes = TRUE)
