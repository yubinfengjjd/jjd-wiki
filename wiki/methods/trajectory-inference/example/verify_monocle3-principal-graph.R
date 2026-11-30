args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "monocle3_principal_graph.R"))
set.seed(42)
nc <- 120; ng <- 60
t_true <- seq(0, 1, length.out=nc)
cnt <- matrix(rpois(ng * nc, lambda=3), nrow=ng, ncol=nc,
              dimnames=list(paste0("G", seq_len(ng)), paste0("SYN_C", seq_len(nc))))
umap <- cbind(UMAP_1 = t_true * 5 + rnorm(nc, 0, 0.2), UMAP_2 = sin(t_true * pi) + rnorm(nc, 0, 0.2))
rownames(umap) <- colnames(cnt)
cmeta <- data.frame(cell_type = ifelse(t_true < 0.25, "Root", "Branch"), row.names=colnames(cnt))
res <- run_monocle3_principal_graph(cnt, cmeta, umap, root_col="cell_type", root_value="Root")
stopifnot(inherits(res$cds, "cell_data_set"), nrow(res$pseudotime_df) == nc, all(is.finite(res$pseudotime_df$pseudotime)))
cat("VERIFY_PASS monocle3_principal_graph root=", res$root_pr_node, "\n")

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Rooted native CDS and finite synthetic pseudotime\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
