args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "bayesprism_bulk_deconv.R"))
set.seed(42)
ng <- 180; nc <- 60; nb <- 10
gnames <- c("PDCD1","TIGIT","CD276", paste0("G", seq_len(ng - 3)))
sc <- matrix(rpois(ng*nc, lambda=4), nrow=ng, ncol=nc, dimnames=list(gnames, paste0("SYN_SC", seq_len(nc))))
cts <- rep(c("Fib_A","Tcell","Epi"), each=20)
sc[4:30,  cts=="Fib_A"] <- sc[4:30,  cts=="Fib_A"] + 15L
sc[31:60, cts=="Tcell"] <- sc[31:60, cts=="Tcell"] + 15L
sc[61:90, cts=="Epi"]   <- sc[61:90, cts=="Epi"]   + 15L
bk_raw <- matrix(rpois(ng*nb, lambda=100), nrow=ng, ncol=nb, dimnames=list(gnames, paste0("SYN_BK", seq_len(nb))))
bk_raw[4:30, 1:5] <- bk_raw[4:30, 1:5] + 150L
# 1) Raw integer counts entry (no 2^x-1)
th <- run_bayesprism_deconv(bk_raw, sc, cts, input_scale="raw_counts", chain_length=40L, burn_in=20L, n_cores=1L)
stopifnot(nrow(th) == nb, max(abs(rowSums(th[, -1]) - 1)) < 1e-4)
# 2) Anti-circularity branch excluding target_genes + per-sample group table
ac <- run_bayesprism_anticircular_groups(bk_raw, sc, cts, anchor_type="Fib_A", target_genes=c("PDCD1","TIGIT","CD276"),
                                         chain_length=40L, burn_in=20L, n_cores=1L)
stopifnot(nrow(ac$sample_groups) == nb, nrow(ac$stats) == 3L, length(ac$excluded_overlap_genes) == 3L)
cat("VERIFY_PASS bayesprism_bulk_deconv raw_n=", nrow(th), "excluded_overlap=", length(ac$excluded_overlap_genes), "\n")

legacy_log2 <- round(log2(bk_raw + 1))
equivalent_raw <- 2^legacy_log2 - 1
set.seed(42)
named <- run_bayesprism_deconv(bulk_log2_mat = legacy_log2, sc_counts_mat = sc,
                              cell_types = cts, chain_length = 40L, burn_in = 20L, n_cores = 1L)
set.seed(42)
positional <- run_bayesprism_deconv(legacy_log2, sc, cts, 40L, 20L, 1L)
set.seed(42)
explicit_raw <- run_bayesprism_deconv(equivalent_raw, sc, cts, 40L, 20L, 1L, input_scale = "raw_counts")
stopifnot(identical(named, positional), isTRUE(all.equal(named, explicit_raw, tolerance = 1e-12)))
score <- ac$sample_groups$anchor_score_no_overlap
stopifnot(identical(ac$sample_groups$group_no_overlap,
                    ifelse(score > median(score), "high", "low")))

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Legacy named and positional calls, explicit raw-count equivalence on exactly invertible inputs, and target-overlap exclusion with strict median groups\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
