args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "rctd_spatial_deconv.R"))
set.seed(42)
# Layer-1 sparse RCTD check (synthetic 3 celltypes, 200 genes, 30 spots)
ng <- 200; nref <- 90; nsp <- 30
gnames <- paste0("G", seq_len(ng))
ref <- matrix(rpois(ng*nref, lambda=2), nrow=ng, ncol=nref, dimnames=list(gnames, paste0("SYN_R", seq_len(nref))))
rct <- rep(c("CT_A","CT_B","CT_C"), each=30)
ref[1:40,   rct=="CT_A"] <- ref[1:40,   rct=="CT_A"] + 30L
ref[41:80,  rct=="CT_B"] <- ref[41:80,  rct=="CT_B"] + 30L
ref[81:120, rct=="CT_C"] <- ref[81:120, rct=="CT_C"] + 30L
st <- matrix(rpois(ng*nsp, lambda=5), nrow=ng, ncol=nsp, dimnames=list(gnames, paste0("SYN_S", seq_len(nsp))))
st[1:40, 1:15] <- st[1:40, 1:15] + 25L
coords <- data.frame(x = seq_len(nsp), y = rep(1:5, length.out=nsp))
w_df <- run_rctd_spatial_deconv(Matrix::Matrix(st, sparse=TRUE), coords, Matrix::Matrix(ref, sparse=TRUE), rct,
                                doublet_mode="full", umi_min=10L, fc_cutoff=0.5, fc_cutoff_reg=0.75, max_cores=1L)
stopifnot(nrow(w_df) > 0L, all(c("barcode","CT_A","CT_B","CT_C") %in% colnames(w_df)))

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Sparse synthetic RCTD full mode, paired cutoff settings, and cell-type weight columns\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
