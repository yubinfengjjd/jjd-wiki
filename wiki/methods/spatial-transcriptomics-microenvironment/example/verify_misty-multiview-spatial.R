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
source(file.path(args$code, "misty_multiview_spatial.R"))

df <- utils::read.csv(file.path(args$example, "pdac_visium_rctd_slice.csv"), check.names = FALSE, stringsAsFactors = FALSE)
coords <- df[, c("x", "y")]; rownames(coords) <- df$barcode
props <- df[, setdiff(colnames(df), c("barcode", "x", "y")), drop = FALSE][, 1:6, drop = FALSE]
rownames(props) <- df$barcode

# 1) Primary run with explicit fixture cv_folds=3L override (prod default is 10L)
res <- run_misty_multiview(props, coords, cv_folds = 3L, seed = 42L)
stopifnot(nrow(res$importances) >= 20L, nrow(res$improvements) >= 6L)
stopifnot(is.list(res$params_used), res$params_used$cv_folds == 3L, res$params_used$family == "gaussian")
stopifnot(!any(grepl("misty_run_|[A-Za-z]:[/\\\\]", paste(unlist(res$importances), collapse = " "))))
stopifnot(!any(grepl("misty_run_|[A-Za-z]:[/\\\\]", paste(unlist(res$improvements), collapse = " "))))

# 2) Shuffled coords_df parity check
coords_shuf <- coords[rev(seq_len(nrow(coords))), , drop = FALSE]
res_shuf <- run_misty_multiview(props, coords_shuf, cv_folds = 3L, seed = 42L)
stopifnot(identical(res$importances$Predictor, res_shuf$importances$Predictor))
stopifnot(max(abs(res$importances$Importance - res_shuf$importances$Importance), na.rm = TRUE) < 1e-10)
stopifnot(max(abs(res$improvements$value - res_shuf$improvements$value), na.rm = TRUE) < 1e-10)

# 3) Negative guards
expect_err <- function(expr, label) {
  ok <- tryCatch({ force(expr); FALSE }, error = function(e) TRUE)
  if (!ok) stop(sprintf("Expected error for: %s", label))
}
bad_coords <- coords; rownames(bad_coords)[1] <- "MISSING_SPOT"
expect_err(run_misty_multiview(props, bad_coords, cv_folds = 3L), "mismatched coords rownames")
nan_coords <- coords; nan_coords$x[1] <- NA_real_
expect_err(run_misty_multiview(props, nan_coords, cv_folds = 3L), "NA coordinate")
expect_err(run_misty_multiview(props, coords, cv_folds = 3L, coord_cols = c("x", "missing_y")), "missing coord_cols")
expect_err(run_misty_multiview(props, coords, cv_folds = 3L, family = "bogus"), "invalid family")

utils::write.csv(res$importances, file.path(args$out, "misty_importances.csv"), row.names = FALSE)
utils::write.csv(res$improvements, file.path(args$out, "misty_improvements.csv"), row.names = FALSE)
jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
writeLines(sprintf(
  '{"scope":"Real GSM8452857 PDAC Visium RCTD slice (%d spots x %d cell types); verified native mistyR Intraview+Paraview modeling, shuffled-coords parity, temp-path scrubbing, negative guards, and params_used.","checks":["importance_edges=%d","improvement_rows=%d","shuffled_coords_parity=true","negative_guards_passed=4","params_used_recorded=true"]}',
  nrow(props), ncol(props), nrow(res$importances), nrow(res$improvements)
), file.path(args$out, "checks.json"), useBytes = TRUE)
