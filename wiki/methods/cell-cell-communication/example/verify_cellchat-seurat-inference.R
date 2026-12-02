args <- commandArgs(trailingOnly = TRUE)
code_dir <- args[match("--code", args) + 1L]
output_dir <- args[match("--out", args) + 1L]
source(file.path(code_dir, "cellchat_seurat_inference.R"))
set.seed(42)

expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

genes <- unique(c("VEGFA","KDR","FLT1","TGFB1","TGFBR1","TGFBR2","COL1A1","CD44","FN1","ITGB1","MIF","CD74","CXCR4","LGALS9","HAVCR2",
                  paste0("BG", seq_len(60))))
nc <- 60
cnt <- matrix(rpois(length(genes)*nc, lambda=1), nrow=length(genes), ncol=nc,
              dimnames=list(genes, paste0("SYN_C", seq_len(nc))))
cnt[c("VEGFA","TGFB1","COL1A1","FN1","MIF"), 1:30] <- 25L
cnt[c("KDR","FLT1","TGFBR1","TGFBR2","CD44","ITGB1","CD74","CXCR4"), 31:60] <- 25L
cnt_sp <- Matrix::Matrix(cnt, sparse=TRUE)
cd <- data.frame(cell_type = rep(c("Sender", "Receiver"), each=30), stringsAsFactors=FALSE)
legacy_categories <- c("Secreted Signaling", "ECM-Receptor", "Cell-Cell Contact")

expect_error(run_cellchat_inference(cnt_sp, cd, nboot=1L, min_cells=0L, comm_type="invalid_mode"))

r_leg <- run_cellchat_inference(
  cnt_sp, cd, nboot=10L, min_cells=5L, seed=42L,
  db_categories=legacy_categories, return_object=FALSE
)
stopifnot(is.list(r_leg), !("object" %in% names(r_leg)), is.data.frame(r_leg$edges))
params_leg <- r_leg$params_used
stopifnot(
  identical(params_leg$nboot, 10L),
  identical(params_leg$min_cells, 5L),
  identical(params_leg$db_categories, legacy_categories),
  identical(params_leg$return_object, FALSE)
)

r_full <- run_cellchat_inference(
  cnt_sp, cd, nboot=10L, min_cells=5L, seed=42L,
  db_categories="all", return_object=TRUE
)
stopifnot(isS4(r_full$object), inherits(r_full$object, "CellChat"), nrow(r_full$object@DB$interaction) == 3233L, !is.null(r_full$object@netP))
params_full <- r_full$params_used
stopifnot(identical(params_full$db_categories, "all"), identical(params_full$return_object, TRUE))

cd3 <- data.frame(cell_type = c(rep("Sender", 30), rep("Receiver", 25), rep("Tiny", 5)), stringsAsFactors=FALSE)
r_custom <- run_cellchat_inference(
  cnt_sp, cd3, nboot=25L, min_cells=5L, seed=42L,
  db_categories=legacy_categories, return_object=TRUE,
  min_group_cells=6L, thresh_pc=0.05, thresh_fc=0.05, thresh_p=0.2,
  comm_type="triMean"
)
params_custom <- r_custom$params_used
stopifnot(
  identical(params_custom$nboot, 25L),
  identical(params_custom$thresh_pc, 0.05),
  identical(params_custom$thresh_fc, 0.05),
  identical(params_custom$thresh_p, 0.2),
  identical(params_custom$min_group_cells, 6L),
  identical(params_custom$comm_type, "triMean")
)
stopifnot(!("Tiny" %in% as.character(r_custom$object@meta$group)))

object_file <- tempfile(fileext = ".rds")
saveRDS(r_full$object, object_file)
stopifnot(isS4(readRDS(object_file)), identical(readRDS(object_file)@netP, r_full$object@netP))
unlink(object_file)

cat("VERIFY_PASS cellchat_seurat_inference legacy_edges=", nrow(r_leg$edges), "full_db=", nrow(r_full$object@DB$interaction), "s4_ok=TRUE\n")
writeLines(
  "{\"scope\": \"Synthetic fixture regression for legacy 3-category and production all-category CellChat inference\", \"checks\": [\"legacy list without object and params_used exact\", \"full 3233-pair database with native S4 netP RDS reload\", \"custom nboot thresholds min_group_cells filtering and comm_type recorded\", \"invalid comm_type stops\"]}",
  file.path(output_dir, "checks.json"),
  useBytes = TRUE
)
