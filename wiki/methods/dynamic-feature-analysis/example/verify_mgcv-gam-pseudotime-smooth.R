args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "mgcv_gam_pseudotime_smooth.R"))
set.seed(42)
nc <- 100
pt <- seq(0, 10, length.out=nc)
expr <- rbind(
  ACTA2 = sin(pt / 2) + rnorm(nc, 0, 0.15),
  RGS5  = cos(pt / 2) + rnorm(nc, 0, 0.15)
)
colnames(expr) <- paste0("SYN_C", seq_len(nc))
res <- run_mgcv_gam_pseudotime_smooth(expr, pt, genes=c("ACTA2", "RGS5"), n_grid=50L)
stopifnot(nrow(res$curves) == 100L, all(c("gene","pseudotime","fitted_expr","ci_low","ci_high","gam_p") %in% colnames(res$curves)))
stopifnot(all(sapply(res$fits, inherits, "gam")))
cat("VERIFY_PASS mgcv_gam_pseudotime_smooth rows=", nrow(res$curves), "\n")

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Native GAM fits and predictions on synthetic pseudotime\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
