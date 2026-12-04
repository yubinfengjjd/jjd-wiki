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
  nzchar(pu$seurat_version),
  nzchar(pu$seuratobject_version),
  nzchar(pu$estimator)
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
