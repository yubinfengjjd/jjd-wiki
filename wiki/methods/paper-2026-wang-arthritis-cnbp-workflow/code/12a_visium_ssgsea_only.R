#!/usr/bin/env Rscript
# Item #133 Plan A — Standalone Full-Gene GSE228972 Visium ssGSEA (GSM7146857 + GSM7146858)
# Zero hardcoded paths: uses WORK_ROOT env var or current working directory.

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(data.table)
  library(msigdbr)
  library(GSVA)
})

set.seed(42)
WORK_ROOT <- Sys.getenv("WORK_ROOT", unset = getwd())
DATA_DIR  <- file.path(WORK_ROOT, "data", "GSE228972")
OUT_DIR   <- file.path(WORK_ROOT, "transfer_wave2")
TMP_VIS   <- file.path(WORK_ROOT, "tmp", "visium_unpacked")
dir.create(TMP_VIS, recursive = TRUE, showWarnings = FALSE)

# Unpack GSE228972_RAW.tar into tmp/visium_unpacked if needed
tar_p <- file.path(DATA_DIR, "GSE228972_RAW.tar")
if (file.exists(tar_p) && length(list.files(TMP_VIS, pattern = "GSM7146858")) == 0L) {
  utils::untar(tar_p, exdir = TMP_VIS)
}

all_gs_df <- rbind(
  msigdbr(species = "Homo sapiens", collection = "H")[, c("gs_name", "gene_symbol")],
  msigdbr(species = "Homo sapiens", collection = "C2", subcollection = "CP:REACTOME")[, c("gs_name", "gene_symbol")],
  msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:BP")[, c("gs_name", "gene_symbol")],
  msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:CC")[, c("gs_name", "gene_symbol")]
)
get_gs <- function(nm) unique(all_gs_df$gene_symbol[all_gs_df$gs_name == nm])

vis_gs <- list(
  MHC_CLASS_II_REACTOME = get_gs("REACTOME_MHC_CLASS_II_ANTIGEN_PRESENTATION"),
  MHC_CLASS_II_GOCC     = get_gs("GOCC_MHC_CLASS_II_PROTEIN_COMPLEX"),
  ACUTE_INFLAMMATION    = get_gs("GOBP_REGULATION_OF_ACUTE_INFLAMMATORY_RESPONSE"),
  T_CELL_DIFF           = get_gs("GOBP_T_CELL_DIFFERENTIATION_INVOLVED_IN_IMMUNE_RESPONSE"),
  HALLMARK_GLYCOLYSIS   = get_gs("HALLMARK_GLYCOLYSIS"),
  REACTOME_PYRUVATE     = get_gs("REACTOME_PYRUVATE_METABOLISM"),
  HALLMARK_INFLAMM      = get_gs("HALLMARK_INFLAMMATORY_RESPONSE")
)
vis_key_genes <- c("MYC", "ENO1", "LDHA", "LDHB", "PKM", "TNFSF14", "CNBP", "CD68", "ANXA1", "FPR3", "CD86", "CD28")

st_c2l <- fread(file.path(OUT_DIR, "s13_visium_spots_c2l.tsv.gz"))
slide_dfs <- list()

for (gsm in unique(st_c2l$sample)) {
  sub_c2l <- st_c2l[sample == gsm]
  # Find mtx/barcodes/features matching this GSM in TMP_VIS or DATA_DIR
  mtx_f <- list.files(c(TMP_VIS, DATA_DIR), pattern = paste0(gsm, ".*matrix\\.mtx(\\.gz)?$"), full.names = TRUE, recursive = TRUE)
  bc_f  <- list.files(c(TMP_VIS, DATA_DIR), pattern = paste0(gsm, ".*barcodes\\.tsv(\\.gz)?$"), full.names = TRUE, recursive = TRUE)
  ft_f  <- list.files(c(TMP_VIS, DATA_DIR), pattern = paste0(gsm, ".*features\\.tsv(\\.gz)?$"), full.names = TRUE, recursive = TRUE)
  h5_f  <- list.files(c(TMP_VIS, DATA_DIR), pattern = paste0(gsm, ".*\\.h5$"), full.names = TRUE, recursive = TRUE)

  if (length(h5_f) >= 1L) {
    cnt <- Seurat::Read10X_h5(h5_f[1])
  } else if (length(mtx_f) >= 1L && length(bc_f) >= 1L && length(ft_f) >= 1L) {
    stage_d <- file.path(TMP_VIS, paste0("stage_", gsm))
    dir.create(stage_d, recursive = TRUE, showWarnings = FALSE)
    file.copy(mtx_f[1], file.path(stage_d, "matrix.mtx.gz"), overwrite = TRUE)
    file.copy(bc_f[1],  file.path(stage_d, "barcodes.tsv.gz"), overwrite = TRUE)
    file.copy(ft_f[1],  file.path(stage_d, "features.tsv.gz"), overwrite = TRUE)
    cnt <- Seurat::Read10X(data.dir = stage_d)
  } else {
    stop(sprintf("Cannot locate matrix for %s", gsm))
  }
  if (is.list(cnt)) cnt <- cnt[[1]]

  common_bc <- intersect(sub_c2l$barcode, colnames(cnt))
  message(sprintf("  [Visium %s] full matrix %d genes x %d spots (matched %d/%d c2l barcodes)",
                  gsm, nrow(cnt), ncol(cnt), length(common_bc), nrow(sub_c2l)))
  sub_cnt <- cnt[, common_bc, drop = FALSE]
  lib <- Matrix::colSums(sub_cnt); lib[lib == 0] <- 1
  norm_m <- log1p(t(t(sub_cnt) / lib * 1e4))
  keep_g <- Matrix::rowSums(sub_cnt > 0) >= 3L
  expr_dense <- as.matrix(norm_m[keep_g, , drop = FALSE])
  ss_par <- GSVA::ssgseaParam(exprData = expr_dense, geneSets = vis_gs, normalize = TRUE)
  ss_mat <- GSVA::gsva(ss_par, verbose = FALSE)

  out_s <- data.table(sample = gsm, barcode = common_bc)
  for (pn in rownames(ss_mat)) out_s[[paste0("ssgsea_", pn)]] <- round(as.numeric(ss_mat[pn, ]), 5)
  for (g in vis_key_genes) {
    out_s[[paste0("expr_", g)]] <- if (g %in% rownames(norm_m)) round(as.numeric(norm_m[g, ]), 4) else 0.0
  }
  slide_dfs[[gsm]] <- out_s
}

vis_ss_dt <- rbindlist(slide_dfs)
c2l_keep <- intersect(c("sample", "barcode", "array_row", "array_col", "spatial_x", "spatial_y",
                        grep("^c2l_", colnames(st_c2l), value = TRUE)), colnames(st_c2l))
vis_merged <- merge(st_c2l[, ..c2l_keep], vis_ss_dt, by = c("sample", "barcode"), all.x = TRUE)
fwrite(vis_merged, file.path(OUT_DIR, "s13_visium_spots_spatial_ssgsea.tsv.gz"), sep = "\t")
message(sprintf("[12a VISIUM SSGSEA DONE] rows=%d, cols=%d", nrow(vis_merged), ncol(vis_merged)))
