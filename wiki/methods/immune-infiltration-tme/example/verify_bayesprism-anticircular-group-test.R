#!/usr/bin/env Rscript
# Verification driver for immune-infiltration-tme / bayesprism-anticircular-group-test
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)

# Standalone single-file source() ONLY (must auto-locate sibling bayesprism_bulk_deconv.R)
script_path <- file.path(args$code, "bayesprism_anticircular_group_test.R")
source(script_path)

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

# 1) Primary log2_cpm1 scale (explicit small-fixture chain_length=40L/burn_in=20L, prod defaults stay 1000L/500L)
res <- run_bayesprism_anticircular_group_test(
  bk_raw, sc, cts,
  anchor_type = "Fib_A",
  target_genes = c("PDCD1", "TIGIT", "CD276"),
  chain_length = 40L, burn_in = 20L, n_cores = 1L,
  expr_scale = "log2_cpm1", update_gibbs = FALSE, seed = 42L
)
pu <- res$params_used
score <- res$sample_groups$anchor_score_no_overlap
stopifnot(
  nrow(res$sample_groups) == nb,
  nrow(res$stats) == 3L,
  length(res$excluded_overlap_genes) == 3L,
  identical(res$sample_groups$group_no_overlap, ifelse(score > stats::median(score), "high", "low")),
  all(is.finite(res$stats$wilcox_p) & res$stats$p_adj_BH >= res$stats$wilcox_p - 1e-12),
  pu$n_high >= 1L && pu$n_low >= 1L,
  identical(pu$expr_scale, "log2_cpm1"),
  identical(pu$estimator, "bayesprism_anticircular_median_split_wilcoxon_sensitivity"),
  nzchar(pu$bayesprism_version),
  nzchar(pu$stats_version)
)

# 2) Fresh child R session standalone single-file source() regression test
tmp_dir_child <- file.path(args$out, "_fresh_session_check")
dir.create(tmp_dir_child, recursive = TRUE, showWarnings = FALSE)
on.exit(unlink(tmp_dir_child, recursive = TRUE, force = TRUE), add = TRUE)
tmp_rds <- file.path(tmp_dir_child, "inputs.rds")
tmp_r <- file.path(tmp_dir_child, "child.R")
saveRDS(list(bk_raw = bk_raw, sc = sc, cts = cts), tmp_rds)
writeLines(c(
  sprintf("source(%s)", deparse(normalizePath(script_path, winslash = "/"))),
  sprintf("d <- readRDS(%s)", deparse(normalizePath(tmp_rds, winslash = "/"))),
  "out <- run_bayesprism_anticircular_group_test(d$bk_raw, d$sc, d$cts, anchor_type='Fib_A', target_genes=c('PDCD1','TIGIT'), chain_length=20L, burn_in=10L, n_cores=1L, update_gibbs=FALSE, seed=42L)",
  "stopifnot(nrow(out$stats) == 2L, length(out$excluded_overlap_genes) == 2L)"
), tmp_r)
rscript_bin <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
child_rc <- system2(rscript_bin, c("--vanilla", tmp_r), stdout = TRUE, stderr = TRUE)
child_status <- attr(child_rc, "status")
unlink(tmp_dir_child, recursive = TRUE, force = TRUE)
if (!is.null(child_status) && child_status != 0L) {
  stop(sprintf("Fresh R session single-file source() failed (rc=%d): %s", child_status, paste(child_rc, collapse = "\n")))
}

# 3) Configurable log2_count1 scale works cleanly
res_cnt <- run_bayesprism_anticircular_group_test(
  bk_raw, sc, cts,
  anchor_type = "Fib_A",
  target_genes = c("PDCD1", "TIGIT"),
  chain_length = 30L, burn_in = 15L, n_cores = 1L,
  expr_scale = "log2_count1", update_gibbs = FALSE, seed = 42L
)
stopifnot(identical(res_cnt$params_used$expr_scale, "log2_count1"), "PDCD1_log2count1" %in% colnames(res_cnt$sample_groups))

# 4) Negative guards: absent target_gene, absent anchor_type, invalid expr_scale, identical bulk columns causing empty median-split group!
expect_error(run_bayesprism_anticircular_group_test(bk_raw, sc, cts, anchor_type = "Fib_A", target_genes = c("ABSENT_G"), chain_length = 20L, burn_in = 10L, update_gibbs = FALSE))
expect_error(run_bayesprism_anticircular_group_test(bk_raw, sc, cts, anchor_type = "ABSENT_CT", target_genes = c("PDCD1"), chain_length = 20L, burn_in = 10L, update_gibbs = FALSE))
expect_error(run_bayesprism_anticircular_group_test(bk_raw, sc, cts, anchor_type = "Fib_A", target_genes = c("PDCD1"), expr_scale = "bad_scale", chain_length = 20L, burn_in = 10L, update_gibbs = FALSE))
bk_tied <- matrix(rep(bk_raw[, 1], times = nb), nrow = ng, ncol = nb, dimnames = dimnames(bk_raw))
expect_error(run_bayesprism_anticircular_group_test(bk_tied, sc, cts, anchor_type = "Fib_A", target_genes = c("PDCD1"), chain_length = 20L, burn_in = 10L, update_gibbs = FALSE, seed = 42L))

utils::write.csv(res$sample_groups, file.path(args$out, "anticircular_sample_groups.csv"), row.names = FALSE)
utils::write.csv(res$stats, file.path(args$out, "anticircular_wilcox_stats.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(sprintf(
  '{"scope":"Synthetic 180-gene x 60-cell / 10-bulk anti-circular BayesPrism Wilcoxon sensitivity test; verified fresh-session standalone single-file source(), target-gene overlap exclusion, log2_cpm1 & log2_count1 scales, empty-group median-tie guard, and complete params_used.","checks":["n_samples=%d (n_high=%d, n_low=%d), excluded_overlap=%d","fresh_r_session_single_file_source_verified=true","both_expr_scales_verified=true","tied_empty_group_and_absent_target_rejected=true","params_used_with_versions_complete=true"]}',
  pu$n_samples, pu$n_high, pu$n_low, pu$n_excluded_overlap
), file.path(args$out, "checks.json"), useBytes = TRUE)
