args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "limma_one_vs_rest_pathway.R"))
set.seed(42)
np <- 12; nc <- 45
smat <- matrix(rnorm(np*nc, 0.2, 0.1), nrow=np, ncol=nc, dimnames=list(paste0("PW_", 1:np), paste0("SYN_C", 1:nc)))
cl <- rep(c("C1","C2","C3"), each=15)
smat[1:3, cl=="C1"] <- smat[1:3, cl=="C1"] + 0.8
res <- run_limma_one_vs_rest_pathway(smat, cl)
stopifnot(nrow(res) == np * 3L, all(c("cluster","pathway","logFC","P.Value","adj.P.Val") %in% colnames(res)))
cat("VERIFY_PASS limma_one_vs_rest_pathway rows=", nrow(res), "\n")

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Synthetic one-vs-rest pathway score contrast and BH-adjusted P columns\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
