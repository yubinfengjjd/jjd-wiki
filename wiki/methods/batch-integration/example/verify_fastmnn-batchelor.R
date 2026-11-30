args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "fastmnn_batchelor.R"))
set.seed(42)
ng <- 100; nc <- 80
mat <- matrix(rnorm(ng * nc, mean=2, sd=0.5), nrow=ng, ncol=nc,
              dimnames=list(paste0("G", seq_len(ng)), paste0("SYN_C", seq_len(nc))))
batch <- rep(c("B1", "B2"), each=nc/2)
mat[, batch == "B2"] <- mat[, batch == "B2"] + 0.8
res <- run_fastmnn_batchelor(mat, batch, n_dims=10L, k=10L, seed=42L)
stopifnot(nrow(res$corrected_embedding) == nc, ncol(res$corrected_embedding) == 11L)
cat("VERIFY_PASS fastmnn_batchelor dims=", ncol(res$corrected_embedding)-1L, "\n")

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Synthetic batch correction embedding shape\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
