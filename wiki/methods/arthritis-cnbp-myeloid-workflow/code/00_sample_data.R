#!/usr/bin/env Rscript
# Paper #4 (pmc13169754) — Step 00b: Convert stratified P1 10x matrices into Seurat v5 RDS objects
# and verify non-zero expression for all paper-highlighted genes (seed = 42).
.libPaths(c("E:/research-wiki-env/R-lib/figureya", "E:/research-wiki-env/R-lib-scp/4.5"))
suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(jsonlite)
})

set.seed(42)
base_dir <- "E:/research-wiki-env/sources/papers/pmc13169754"
data_small <- file.path(base_dir, "data_small")
runs_dir <- file.path(base_dir, "runs")

load_10x_to_seurat <- function(dir_10x, out_rds, project_name, key_genes) {
  counts <- Read10X(data.dir = dir_10x)
  meta <- read.csv(file.path(dir_10x, "metadata.csv"), row.names = 1, stringsAsFactors = FALSE)
  common_cells <- intersect(colnames(counts), rownames(meta))
  counts <- counts[, common_cells, drop = FALSE]
  meta <- meta[common_cells, , drop = FALSE]

  obj <- CreateSeuratObject(counts = counts, project = project_name, meta.data = meta, min.cells = 0, min.features = 0)
  obj[["percent.mt"]] <- PercentageFeatureSet(obj, pattern = "^MT-|^mt-")
  obj <- NormalizeData(obj, normalization.method = "LogNormalize", scale.factor = 10000, verbose = FALSE)

  mat_norm <- GetAssayData(obj, assay = "RNA", layer = "data")
  present <- intersect(key_genes, rownames(mat_norm))
  nz_counts <- sapply(present, function(g) sum(mat_norm[g, ] > 0))
  zero_genes <- names(nz_counts[nz_counts == 0])

  saveRDS(obj, file = out_rds)
  cat(sprintf("[%s] Saved %s: %d cells x %d genes | key genes present=%d/%d | zero-expr=%d\n",
              project_name, basename(out_rds), ncol(obj), nrow(obj), length(present), length(key_genes), length(zero_genes)))
  list(
    rds = out_rds,
    n_cells = ncol(obj),
    n_genes = nrow(obj),
    conditions = as.list(table(obj$condition)),
    datasets = as.list(table(obj$dataset)),
    key_genes_present = length(present),
    key_genes_zero = zero_genes
  )
}

pb_keys <- c("CNBP", "CD14", "FCGR3A", "S100A8", "S100A9", "OAZ1", "S100A10", "RNASEK",
             "CXCR2", "ALDH2", "S100P", "CCDC50", "BANK1", "ICAM1", "CSRNP1", "TNFSF14",
             "CD3D", "IL7R", "NCAM1", "CD79A", "LYZ", "RGS10")
syno_keys <- c("CNBP", "CD68", "CD14", "FCGR3A", "C1QB", "C1QC", "IL1B", "APOE", "INHBA",
               "EML4", "CD93", "CPNE3", "CSF3R", "MYC", "ZNF513", "ENO1", "PKM", "LDHA",
               "LDHB", "CD86", "CD28", "ANXA1", "FPR3", "RGS10", "IL7R", "CD3D", "NCAM1",
               "CD79A", "PDGFRA", "MCAM", "FLT1", "HLA-DPB1", "HLA-DPA1", "HLA-DRA")
mouse_keys <- c("Cnbp", "Cd68", "C1qc", "Il1b", "Apoe", "Cd86", "Myc", "Eno1", "Pkm", "Ldha", "H2-Aa", "H2-Ab1")

receipt <- list(
  pb_scrna = load_10x_to_seurat(file.path(data_small, "pb_scrna_10x"), file.path(data_small, "pb_scrna.rds"), "PB_Arthritis", pb_keys),
  synovium_scrna = load_10x_to_seurat(file.path(data_small, "synovium_scrna_10x"), file.path(data_small, "synovium_scrna.rds"), "Synovium_Arthritis", syno_keys),
  mouse_ra_scrna = load_10x_to_seurat(file.path(data_small, "mouse_ra_scrna_10x"), file.path(data_small, "mouse_ra_scrna.rds"), "Mouse_RA", mouse_keys)
)

write_json(receipt, file.path(runs_dir, "step00_seurat_rds_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("DONE_STEP00_R\n")
