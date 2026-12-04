#!/usr/bin/env Rscript
parse_args <- function(a){o<-list();i<-1L;while(i<=length(a)){if(startsWith(a[i],"--")&&i<length(a)){o[[substring(a[i],3L)]]<-a[i+1L];i<-i+2L}else i<-i+1L};o}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "clustering.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(SeuratObject)
})

set.seed(42L)
ng <- 60L; nc <- 120L
cnt <- matrix(stats::rpois(ng * nc, lambda = 2), nrow = ng, ncol = nc,
              dimnames = list(paste0("G", seq_len(ng)), paste0("CELL_", seq_len(nc))))
cnt[1:20, 1:40] <- cnt[1:20, 1:40] + 18L
cnt[21:40, 41:80] <- cnt[21:40, 41:80] + 18L
cnt[41:60, 81:120] <- cnt[41:60, 81:120] + 18L

srt <- Seurat::CreateSeuratObject(counts = cnt, min.cells = 0, min.features = 0)
srt <- Seurat::NormalizeData(srt, verbose = FALSE)
srt <- Seurat::FindVariableFeatures(srt, nfeatures = ng, verbose = FALSE)
srt <- Seurat::ScaleData(srt, verbose = FALSE)
srt <- Seurat::RunPCA(srt, npcs = 20L, verbose = FALSE)

# Explicitly pass small-fixture dims=1:15, k_param=15L (production defaults stay 1:30 / 20L)
res <- run_seurat_clustering(srt, reduction = "pca", dims = 1:15, resolution = 0.5, algorithm = 1L, k_param = 15L, seed = 11L)
res2 <- run_seurat_clustering(srt, reduction = "pca", dims = 1:15, resolution = 0.5, algorithm = 1L, k_param = 15L, seed = 11L)
pu <- attr(res, "params_used")
stopifnot(
  nrow(res) == nc,
  identical(res$cell_id, colnames(srt)),
  is.character(res$cluster),
  identical(res$cluster, res2$cluster),
  pu$n_clusters >= 2L,
  identical(pu$dims, 1:15),
  identical(pu$k_param, 15L),
  identical(pu$algorithm, 1L),
  identical(pu$algorithm_name, "Louvain"),
  identical(pu$graph_name, "RNA_pca_snn"),
  identical(pu$assay, "RNA"),
  nzchar(pu$seurat_version),
  nzchar(pu$seuratobject_version),
  nzchar(pu$estimator)
)

# MAJOR regression (#5): pre-existing RNA_snn graph MUST NOT contaminate clustering on another assay's reduction (altpca)!
set.seed(99L)
nc_alt <- 60L
cnt_a <- matrix(stats::rpois(40L * nc_alt, lambda = 2), nrow = 40L, ncol = nc_alt,
                dimnames = list(paste0("AG", 1:40), paste0("AC_", seq_len(nc_alt))))
cnt_a[1:20, 1:30] <- cnt_a[1:20, 1:30] + 15L
cnt_a[21:40, 31:60] <- cnt_a[21:40, 31:60] + 15L
srt_alt <- Seurat::CreateSeuratObject(counts = cnt_a, min.cells = 0, min.features = 0)
srt_alt <- Seurat::NormalizeData(srt_alt, verbose = FALSE)
srt_alt <- Seurat::FindVariableFeatures(srt_alt, nfeatures = 40L, verbose = FALSE)
srt_alt <- Seurat::ScaleData(srt_alt, verbose = FALSE)
srt_alt <- Seurat::RunPCA(srt_alt, npcs = 10L, verbose = FALSE)
# Create a second assay 'ALT' with an orthogonal 3-group embedding 'altpca'
srt_alt[["ALT"]] <- SeuratObject::CreateAssayObject(counts = cnt_a)
alt_emb <- matrix(stats::rnorm(nc_alt * 5L, sd = 0.05), nrow = nc_alt, ncol = 5L,
                  dimnames = list(colnames(srt_alt), paste0("ALTPCA_", 1:5)))
alt_emb[seq(1L, nc_alt, by = 3L), 1] <- 8.0
alt_emb[seq(2L, nc_alt, by = 3L), 2] <- 8.0
alt_emb[seq(3L, nc_alt, by = 3L), 3] <- 8.0
srt_alt[["altpca"]] <- SeuratObject::CreateDimReducObject(embeddings = alt_emb, key = "ALTPCA_", assay = "ALT")

# Clean baseline (no pre-existing RNA_snn)
res_alt_clean <- run_seurat_clustering(srt_alt, reduction = "altpca", dims = 1:5, resolution = 0.5, k_param = 8L, seed = 11L)
# Now pollute object with an old RNA_snn graph from RNA pca
srt_alt_polluted <- Seurat::FindNeighbors(srt_alt, reduction = "pca", dims = 1:5, k.param = 8L, verbose = FALSE)
stopifnot("RNA_snn" %in% SeuratObject::Graphs(srt_alt_polluted))
res_alt_polluted <- run_seurat_clustering(srt_alt_polluted, reduction = "altpca", dims = 1:5, resolution = 0.5, k_param = 8L, seed = 11L)
res_rna_only <- run_seurat_clustering(srt_alt_polluted, reduction = "pca", dims = 1:5, resolution = 0.5, k_param = 8L, seed = 11L)
stopifnot(
  identical(res_alt_clean$cluster, res_alt_polluted$cluster),
  !identical(res_alt_polluted$cluster, res_rna_only$cluster),
  identical(attr(res_alt_polluted, "params_used")$assay, "ALT"),
  identical(attr(res_alt_polluted, "params_used")$graph_name, "ALT_altpca_snn")
)

# Legacy 7-positional call regression: graph_name appended AFTER seed so 7th positional arg stays seed!
res_pos7 <- run_seurat_clustering(srt_alt, "pca", 1:2, 0.3, 1L, 8L, 11L)
stopifnot(
  identical(attr(res_pos7, "params_used")$seed, 11L),
  identical(attr(res_pos7, "params_used")$graph_name, "RNA_pca_snn")
)

# Negative guards: invalid algorithm, dims overflow, k_param >= ncol, resolution <= 0, missing reduction, non-Seurat object
expect_error(run_seurat_clustering(srt, reduction = "pca", dims = 1:15, algorithm = 9L))
expect_error(run_seurat_clustering(srt, reduction = "pca", dims = 1:99))
expect_error(run_seurat_clustering(srt, reduction = "pca", dims = 1:15, k_param = nc))
expect_error(run_seurat_clustering(srt, reduction = "pca", dims = 1:15, resolution = 0))
expect_error(run_seurat_clustering(srt, reduction = "umap", dims = 1:2))
expect_error(run_seurat_clustering(cnt, reduction = "pca", dims = 1:5))

utils::write.csv(res, file.path(args$out, "seurat_clusters.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}
writeLines(
  sprintf(
    '{"scope":"Synthetic 120-cell 3-cluster Seurat PCA fixture (explicit dims=1:15, k_param=15L; production defaults 1:30 / 20L); verified Seurat FindNeighbors + FindClusters determinism, invalid algorithm/dims/k_param/resolution/reduction rejection, and complete params_used receipt.","checks":["cells=%d, clusters=%d","deterministic_seed_parity=true","invalid_algorithm_dims_kparam_rejected=true","params_used_with_versions_complete=true"]}',
    nc, pu$n_clusters
  ),
  file.path(args$out, "checks.json"),
  useBytes = TRUE
)
