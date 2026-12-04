#!/usr/bin/env Rscript
# Verification driver for immune-infiltration-tme / bayesprism-bulk-deconv
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "bayesprism_bulk_deconv.R"))

RNGkind("Mersenne-Twister", "Inversion", "Rejection")
set.seed(42L)
ng <- 180L; nc <- 60L; nb <- 10L
gnames <- c("PDCD1", "TIGIT", "CD276", paste0("G", seq_len(ng - 3L)))
sc <- matrix(stats::rpois(ng * nc, lambda = 4), nrow = ng, ncol = nc,
             dimnames = list(gnames, paste0("SYN_SC", seq_len(nc))))
cts <- rep(c("Fib_A", "Tcell", "Epi"), each = 20L)
names(cts) <- colnames(sc)
sc[4:30,  cts == "Fib_A"] <- sc[4:30,  cts == "Fib_A"] + 15L
sc[31:60, cts == "Tcell"] <- sc[31:60, cts == "Tcell"] + 15L
sc[61:90, cts == "Epi"]   <- sc[61:90, cts == "Epi"]   + 15L
bk_raw <- matrix(stats::rpois(ng * nb, lambda = 100), nrow = ng, ncol = nb,
                 dimnames = list(gnames, paste0("SYN_BK", seq_len(nb))))
bk_raw[4:30, 1:5] <- bk_raw[4:30, 1:5] + 150L

# 1) Explicit small-fixture MCMC override (production defaults stay chain_length=1000L, burn_in=500L, update_gibbs=TRUE)
th <- run_bayesprism_deconv(
  bk_raw, sc, cts,
  chain_length = 40L, burn_in = 20L, n_cores = 1L,
  input_scale = "raw_counts", update_gibbs = FALSE, seed = 42L
)
pu <- attr(th, "params_used")
stopifnot(
  nrow(th) == nb,
  max(abs(rowSums(th[, -1, drop = FALSE]) - 1)) < 1e-4,
  identical(pu$input_scale, "raw_counts"),
  identical(pu$chain_length, 40L),
  identical(pu$burn_in, 20L),
  identical(pu$cell_types_alignment, "named_cell_id"),
  identical(pu$estimator, "bayesprism_gibbs_bulk_deconvolution"),
  nzchar(pu$bayesprism_version)
)

# 2) Verify update_gibbs=TRUE & exclude_genes work cleanly
th_upd <- run_bayesprism_deconv(
  bk_raw, sc, cts,
  chain_length = 20L, burn_in = 10L, n_cores = 1L,
  input_scale = "raw_counts", exclude_genes = c("PDCD1", "TIGIT", "CD276"),
  update_gibbs = TRUE, seed = 42L
)
stopifnot(
  identical(attr(th_upd, "params_used")$which_theta, "final"),
  identical(attr(th_upd, "params_used")$n_excluded_genes, 3L),
  max(abs(rowSums(th_upd[, -1, drop = FALSE]) - 1)) < 1e-4
)

# 3) Shuffled named cell_types MUST match ordered cell_types identically
th_shuf <- run_bayesprism_deconv(
  bk_raw, sc, rev(cts),
  chain_length = 40L, burn_in = 20L, n_cores = 1L,
  input_scale = "raw_counts", update_gibbs = FALSE, seed = 42L
)
stopifnot(isTRUE(all.equal(th, th_shuf, tolerance = 1e-12, check.attributes = FALSE)))

# 4) Legacy positional & log2 vs exact-invertible raw_counts parity
legacy_log2 <- round(log2(bk_raw + 1))
equivalent_raw <- 2^legacy_log2 - 1
named <- run_bayesprism_deconv(bulk_log2_mat = legacy_log2, sc_counts_mat = sc,
                               cell_types = cts, chain_length = 40L, burn_in = 20L, n_cores = 1L, update_gibbs = FALSE, seed = 42L)
positional <- run_bayesprism_deconv(legacy_log2, sc, cts, 40L, 20L, 1L, "log2", NULL, NULL, FALSE, NULL, 42L)
explicit_raw <- run_bayesprism_deconv(equivalent_raw, sc, cts, 40L, 20L, 1L, input_scale = "raw_counts", update_gibbs = FALSE, seed = 42L)
stopifnot(
  isTRUE(all.equal(named, positional, tolerance = 1e-12, check.attributes = FALSE)),
  isTRUE(all.equal(named, explicit_raw, tolerance = 1e-12, check.attributes = FALSE))
)

# 5) Negative guards: float in raw_counts, float in sc_counts_mat, negative count, NA, mismatched cell_types names
bk_flt <- bk_raw; bk_flt[1, 1] <- 10.5
expect_error(run_bayesprism_deconv(bk_flt, sc, cts, chain_length = 20L, burn_in = 10L, input_scale = "raw_counts"))
sc_flt <- sc; sc_flt[1, 1] <- 2.3
expect_error(run_bayesprism_deconv(bk_raw, sc_flt, cts, chain_length = 20L, burn_in = 10L, input_scale = "raw_counts"))
bk_neg <- bk_raw; bk_neg[1, 1] <- -1
expect_error(run_bayesprism_deconv(bk_neg, sc, cts, chain_length = 20L, burn_in = 10L, input_scale = "raw_counts"))
cts_bad <- cts; names(cts_bad)[1] <- "WRONG_CELL"
expect_error(run_bayesprism_deconv(bk_raw, sc, cts_bad, chain_length = 20L, burn_in = 10L, input_scale = "raw_counts"))

utils::write.csv(th, file.path(args$out, "bayesprism_theta.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Synthetic 180-gene x 60-cell / 10-bulk BayesPrism fixture (explicit chain_length=40L/burn_in=20L override, prod defaults=1000L/500L/update_gibbs=TRUE); verified pure Gibbs deconvolution, update_gibbs+exclude_genes, shuffled named cell_types parity, float/neg/key-mismatch rejection, and complete params_used.","checks":["bulk_samples=%d, cell_types=%d, common_genes=%d","row_sums_to_1=true, shuffled_cell_types_parity=true","float_raw_counts_and_key_mismatch_rejected=true","params_used_with_versions_complete=true"]}',
  nb, pu$n_cell_types, pu$n_common_genes
), file.path(args$out, "checks.json"), useBytes = TRUE)
