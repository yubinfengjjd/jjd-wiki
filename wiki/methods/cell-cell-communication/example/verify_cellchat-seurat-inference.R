args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "cellchat_seurat_inference.R"))
set.seed(42)
# Synthetic sparse matrix with known secreted + non-protein L-R genes from CellChatDB.human
genes <- unique(c("VEGFA","KDR","FLT1","TGFB1","TGFBR1","TGFBR2","COL1A1","CD44","FN1","ITGB1","MIF","CD74","CXCR4","LGALS9","HAVCR2",
                  paste0("BG", seq_len(60))))
nc <- 60
cnt <- matrix(rpois(length(genes)*nc, lambda=1), nrow=length(genes), ncol=nc,
              dimnames=list(genes, paste0("SYN_C", seq_len(nc))))
cnt[c("VEGFA","TGFB1","COL1A1","FN1","MIF"), 1:30] <- 25L
cnt[c("KDR","FLT1","TGFBR1","TGFBR2","CD44","ITGB1","CD74","CXCR4"), 31:60] <- 25L
cnt_sp <- Matrix::Matrix(cnt, sparse=TRUE)
cd <- data.frame(cell_type = rep(c("Sender", "Receiver"), each=30), stringsAsFactors=FALSE)
# 1) Legacy regression check (default 3 categories, return_object=FALSE)
r_leg <- run_cellchat_inference(cnt_sp, cd, nboot=10L, min_cells=5L, seed=42L)
stopifnot(is.list(r_leg), !("object" %in% names(r_leg)), is.data.frame(r_leg$edges))
# 2) New switch check (db_categories="all" -> 3,233 pairs + return_object=TRUE -> S4 with @netP)
r_full <- run_cellchat_inference(cnt_sp, cd, nboot=10L, min_cells=5L, seed=42L, db_categories="all", return_object=TRUE)
stopifnot(isS4(r_full$object), inherits(r_full$object, "CellChat"), nrow(r_full$object@DB$interaction) == 3233L, !is.null(r_full$object@netP))
cat("VERIFY_PASS cellchat_seurat_inference legacy_edges=", nrow(r_leg$edges), "full_db=", nrow(r_full$object@DB$interaction), "s4_ok=TRUE\n")

object_file <- tempfile(fileext = ".rds")
saveRDS(r_full$object, object_file)
stopifnot(isS4(readRDS(object_file)), identical(readRDS(object_file)@netP, r_full$object@netP))
unlink(object_file)

writeLines("{\"scope\": \"Synthetic fixture regression\", \"checks\": [\"Legacy list, full 3233-pair database, native S4 and netP RDS reload\"]}", file.path(output_dir, "checks.json"), useBytes = TRUE)
