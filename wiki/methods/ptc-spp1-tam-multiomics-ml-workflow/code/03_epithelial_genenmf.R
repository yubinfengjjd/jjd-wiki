# 03_epithelial_genenmf.R — pmc13788201
# Fig. 2A-E, SFig. 2A-E, SFig. 3A-B: GeneNMF intratumoral metaprograms on epithelial cells.
# Inputs : data_small/step01_scrna_full_qc.rds (celltype == "Throcytes" subset)
#          data_small/gene_sets/paper_gene_sets.json (verbatim MP1..MP8)
# Outputs: data_small/step03_epi_seurat.rds
#          data_small/fig02/{fig02_mp_umap,fig02_mp_ucell_scores,fig02_mp_similarity,
#                           fig02_mp_genes,fig02_mp8_enrichment,sfig02_nmp_sensitivity}.tsv
#          runs/step03_genenmf_preflight.json, runs/step03_receipt.json

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(dplyr)
  library(data.table)
  library(jsonlite)
  library(GeneNMF)
  library(UCell)
  library(clusterProfiler)
  library(msigdbr)
})

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
ROOT <- .resolve_paper_root()
DSM  <- file.path(ROOT, "data_small")
RUNS <- file.path(ROOT, "runs")
FIG  <- file.path(DSM, "fig02")
dir.create(FIG, showWarnings = FALSE, recursive = TRUE)
dir.create(RUNS, showWarnings = FALSE, recursive = TRUE)

K_GRID        <- 4:9
NMP_GRID      <- 4:12
NMP_FINAL     <- 8
MAX_NMF_CELLS <- 4000
MIN_PER_PT    <- 100
MP_NAMES      <- paste0("MP", 1:8)

write_tsv <- function(x, path) data.table::fwrite(as.data.frame(x), file = path, sep = "\t", quote = FALSE)
write_mtx_tsv <- function(m, path) write.table(m, file = path, sep = "\t", quote = FALSE, col.names = NA)
write_receipt <- function(name, obj) jsonlite::write_json(obj, file.path(RUNS, name), auto_unbox = TRUE, pretty = TRUE, digits = NA)

msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

## ------------------------------------------------------------------ load
msg("Loading step01 QC object")
scr <- readRDS(file.path(DSM, "step01_scrna_full_qc.rds"))
epi <- subset(scr, subset = celltype == "Throcytes")
epi <- JoinLayers(epi)
stopifnot(ncol(epi) > 0)
md <- epi@meta.data
for (cc in c("sample_id", "patient_id", "tissue_group", "ln_status")) stopifnot(cc %in% colnames(md))
msg("Epithelial cells: %d across %d samples, %d patients", ncol(epi),
    length(unique(md$sample_id)), length(unique(md$patient_id)))

## ------------------------------------------------------------------ preflight guard (plan.md 2.1)
dat <- LayerData(epi, assay = "RNA", layer = "data")
dat_fin <- all(is.finite(dat@x))
n_neg <- sum(dat@x < 0)
gene_var <- sparseMatrixStats::rowVars(dat)
n_zerovar_genes <- sum(gene_var == 0 | is.na(gene_var))
n_allzero_genes <- sum(Matrix::rowSums(dat) == 0)
cell_counts <- Matrix::colSums(dat)
n_zero_cells <- sum(cell_counts == 0)

## Remove all-zero genes prior to NMF rank preflight and compute actual per-patient
## numerical matrix rank (SVD singular values > 1e-8) on the actual non-zero expression matrix
nz_gene_mask <- Matrix::rowSums(dat) > 0
dat_nz <- dat[nz_gene_mask, , drop = FALSE]
per_patient <- table(md$patient_id)
per_sample  <- table(md$sample_id)
per_patient_nz_genes <- list()
per_patient_rank <- list()
for (pt in names(per_patient)) {
  sub_m <- dat_nz[, md$patient_id == pt, drop = FALSE]
  sub_m <- sub_m[Matrix::rowSums(sub_m) > 0, , drop = FALSE]
  per_patient_nz_genes[[pt]] <- nrow(sub_m)
  sv <- svd(as.matrix(sub_m), nu = 0, nv = 0)$d
  per_patient_rank[[pt]] <- as.integer(sum(sv > 1e-8))
}
rank_support_ok <- all(unlist(per_patient_rank) >= max(K_GRID)) && nrow(dat_nz) > max(K_GRID)

if (ncol(epi) <= MAX_NMF_CELLS) {
  nmf_cells <- colnames(epi)
  nmf_downsampled <- FALSE
} else {
  set.seed(42)
  sm <- table(md$sample_id)
  quota <- floor(sm / sum(sm) * MAX_NMF_CELLS)
  quota[quota < 1] <- 1
  rem <- MAX_NMF_CELLS - sum(quota)
  if (rem > 0) {
    frac <- sm / sum(sm) * MAX_NMF_CELLS - quota
    top_up <- names(sort(frac, decreasing = TRUE))[seq_len(rem)]
    quota[top_up] <- quota[top_up] + 1
  }
  nmf_cells <- unlist(lapply(names(sm), function(s) {
    cand <- rownames(md)[md$sample_id == s]
    sample(cand, min(length(cand), quota[[s]]), replace = FALSE)
  }), use.names = FALSE)
  nmf_downsampled <- TRUE
  ppt <- table(md[nmf_cells, "patient_id"])
  if (any(ppt < MIN_PER_PT)) {
    need <- MIN_PER_PT - ppt
    for (pt in names(need)[need > 0]) {
      extra <- setdiff(rownames(md)[md$patient_id == pt], nmf_cells)
      nmf_cells <- c(nmf_cells, sample(extra, min(need[[pt]], length(extra)), replace = FALSE))
    }
  }
}
preflight <- list(
  n_cells_total = ncol(epi), n_cells_for_nmf = length(nmf_cells), nmf_downsampled = nmf_downsampled,
  n_genes_raw = nrow(dat), n_allzero_genes_removed = n_allzero_genes,
  n_genes_nonzero_input = nrow(dat_nz), data_all_finite = isTRUE(dat_fin),
  n_negative_values_in_data = n_neg, negatives_clamped_for_nmf = TRUE,
  n_zerovar_genes = n_zerovar_genes, n_zero_cells = n_zero_cells,
  cells_per_patient = as.list(per_patient), cells_per_sample = as.list(per_sample),
  cells_per_patient_nmf = as.list(table(md[nmf_cells, "patient_id"])),
  per_patient_nonzero_genes = per_patient_nz_genes,
  per_patient_matrix_rank = per_patient_rank,
  rank_method = "SVD singular values > 1e-8 on all-zero-filtered non-zero expression matrix per patient",
  k_grid = K_GRID, nmp_grid = NMP_GRID, rank_support_ok = rank_support_ok,
  seed = 42L, max_nmf_cells = MAX_NMF_CELLS, min_cells_per_patient = MIN_PER_PT)
write_receipt("step03_genenmf_preflight.json", preflight)
stopifnot(rank_support_ok)

## ------------------------------------------------------------------ multiNMF per patient, k = 4:9
nmf_md <- md[nmf_cells, , drop = FALSE]
patients <- unique(as.character(nmf_md$patient_id))
obj_list <- lapply(patients, function(p) {
  o <- subset(epi, cells = nmf_cells[nmf_md$patient_id == p])
  o <- JoinLayers(o)
  d <- LayerData(o, assay = "RNA", layer = "data")
  if (any(d@x < 0)) { d@x[d@x < 0] <- 0; LayerData(o[["RNA"]], layer = "data") <- d }
  o
})
names(obj_list) <- patients
kept <- vapply(obj_list, ncol, numeric(1)) > 10
if (any(!kept)) {
  msg("Dropping patients with <=10 NMF cells: %s", paste(patients[!kept], collapse = ","))
  obj_list <- obj_list[kept]
}
msg("Running GeneNMF::multiNMF k=%d..%d on %d patients", min(K_GRID), max(K_GRID), length(obj_list))
nmf_res <- GeneNMF::multiNMF(obj_list, assay = "RNA", slot = "data", k = K_GRID,
                             nfeatures = 3000, L1 = c(0, 0), seed = 42)

## ------------------------------------------------------------------ nMP sensitivity 4:12
run_mp <- function(m) {
  confs <- c(0.8, 0.5, 0.3, 0.2)
  for (cf in confs) {
    res <- tryCatch(
      GeneNMF::getMetaPrograms(nmf_res, nMP = m, metric = "cosine", hclust.method = "ward.D2",
                               specificity.weight = 5, weight.explained = 0.5,
                               max.genes = 200, min.confidence = cf, remove.empty = TRUE),
      error = function(e) e)
    if (!inherits(res, "error") && length(res$metaprograms.genes) > 0) {
      if (cf < 0.8) msg("nMP=%d: fell back to min.confidence=%g", m, cf)
      return(list(res = res, min_confidence = cf))
    }
    if (inherits(res, "error")) msg("nMP=%d min.confidence=%g failed: %s", m, cf, conditionMessage(res))
  }
  stop(sprintf("getMetaPrograms failed for nMP=%d at all confidence levels", m))
}

sens_rows <- list()
mp_runs <- list()
for (m in NMP_GRID) {
  r <- run_mp(m)
  mp_runs[[as.character(m)]] <- r
  mt <- r$res$metaprograms.metrics
  sens_rows[[as.character(m)]] <- data.frame(
    nMP = m, metaprogram = rownames(mt),
    sample_coverage = mt$sampleCoverage, silhouette = mt$silhouette,
    within_similarity = mt$meanSimilarity, n_consensus_genes = mt$numberGenes,
    n_constituent_programs = as.integer(mt$numberPrograms),
    min_confidence_used = r$min_confidence, row.names = NULL)
}
sens <- dplyr::bind_rows(sens_rows)
write_tsv(sens, file.path(FIG, "sfig02_nmp_sensitivity.tsv"))

## ------------------------------------------------------------------ lock nMP = 8
mp8 <- run_mp(NMP_FINAL)
J <- mp8$res$programs.similarity
write_mtx_tsv(J, file.path(FIG, "fig02_mp_similarity.tsv"))

mpg <- mp8$res$metaprograms.genes
mpw <- mp8$res$metaprograms.genes.weights
gene_rows <- lapply(names(mpg), function(nm) {
  g <- mpg[[nm]]; w <- mpw[[nm]]
  data.frame(metaprogram = nm, rank = seq_along(g), gene = g,
             weight = as.numeric(w)[seq_along(g)], row.names = NULL)
})
mp_genes <- dplyr::bind_rows(gene_rows)
write_tsv(mp_genes, file.path(FIG, "fig02_mp_genes.tsv"))
comp <- mp8$res$metaprograms.composition
comp_df <- data.frame(metaprogram = rep(rownames(comp), each = ncol(comp)),
                      program = rep(colnames(comp), times = nrow(comp)),
                      similarity = as.vector(t(comp)), row.names = NULL)
write_tsv(comp_df, file.path(FIG, "fig02_mp_composition.tsv"))

## ------------------------------------------------------------------ UCell scoring on ALL epithelial cells
gs <- jsonlite::read_json(file.path(DSM, "gene_sets", "paper_gene_sets.json"), simplifyVector = TRUE)
paper_mps <- lapply(MP_NAMES, function(n) as.character(gs[[n]]))
names(paper_mps) <- MP_NAMES
denovo_mps <- mpg[MP_NAMES]
denovo_mps <- denovo_mps[!vapply(denovo_mps, is.null, logical(1))]
names(denovo_mps) <- paste0("G", names(denovo_mps))
all_feats <- c(paper_mps, denovo_mps)
all_feats <- lapply(all_feats, function(g) intersect(g, rownames(epi)))
all_feats <- all_feats[lengths(all_feats) > 0]
epi <- UCell::AddModuleScore_UCell(epi, features = all_feats, name = "_UCell", assay = "RNA", slot = "data")

## ------------------------------------------------------------------ MP-space UMAP (paper MP1-8 scores)
mp_cols <- intersect(paste0(MP_NAMES, "_UCell"), colnames(epi@meta.data))
stopifnot(length(mp_cols) >= 2)
mp_emb <- as.matrix(epi@meta.data[, mp_cols])
colnames(mp_emb) <- paste0("MP_", seq_len(ncol(mp_emb)))
epi[["mpred"]] <- Seurat::CreateDimReducObject(embeddings = mp_emb, key = "MP_", assay = "RNA")
epi <- Seurat::RunUMAP(epi, reduction = "mpred", dims = seq_len(ncol(mp_emb)),
                       reduction.name = "mp_umap", reduction.key = "umap_mp_", seed.use = 42)
ump <- Embeddings(epi, "mp_umap")
colnames(ump) <- c("umap_mp_1", "umap_mp_2")

dominant <- sub("_UCell$", "", mp_cols)[max.col(mp_emb, ties.method = "first")]
umap_df <- data.frame(cell_id = colnames(epi), umap_mp_1 = ump[, 1], umap_mp_2 = ump[, 2],
                      dominant_mp = dominant,
                      sample_id = epi$sample_id, patient_id = epi$patient_id,
                      tissue_group = epi$tissue_group, ln_status = epi$ln_status,
                      check.names = FALSE)
write_tsv(umap_df, file.path(FIG, "fig02_mp_umap.tsv"))

sc_df <- data.frame(cell_id = colnames(epi), epi@meta.data[, paste0(names(all_feats), "_UCell")],
                    sample_id = epi$sample_id, patient_id = epi$patient_id,
                    tissue_group = epi$tissue_group, ln_status = epi$ln_status,
                    check.names = FALSE)
write_tsv(sc_df, file.path(FIG, "fig02_mp_ucell_scores.tsv"))

## ------------------------------------------------------------------ Hallmark enrichment of MP8
hmark <- msigdbr::msigdbr(species = "Homo sapiens", collection = "H")
t2g <- hmark[, c("gs_name", "gene_symbol")]
universe <- rownames(epi)
mp8_raw <- mpg[[paste0("MP", NMP_FINAL)]]
if (is.null(mp8_raw)) mp8_raw <- character(0)
mp8_genes <- intersect(mp8_raw, universe)
enr_df <- data.frame()
if (length(mp8_genes) >= 5) {
  enr <- clusterProfiler::enricher(gene = mp8_genes, TERM2GENE = t2g,
                                   universe = universe, pAdjustMethod = "BH",
                                   pvalueCutoff = 1, qvalueCutoff = 1)
  enr_df <- as.data.frame(enr)
}
if (nrow(enr_df) > 0) {
  gr <- t(simplify2array(strsplit(enr_df$GeneRatio, "/")))
  bg <- t(simplify2array(strsplit(enr_df$BgRatio, "/")))
  enr_df$rich_factor <- as.numeric(gr[, 1]) / as.numeric(gr[, 2])
  enr_df$term_size <- as.numeric(bg[, 1])
  enr_df$neglog10_pvalue <- -log10(enr_df$pvalue)
  enr_df <- enr_df[order(-enr_df$rich_factor, -enr_df$neglog10_pvalue), ]
}
write_tsv(enr_df, file.path(FIG, "fig02_mp8_enrichment.tsv"))

## ------------------------------------------------------------------ save object + receipt
saveRDS(epi, file.path(DSM, "step03_epi_seurat.rds"))

write_receipt("step03_receipt.json", list(
  step = "03_epithelial_genenmf",
  inputs = list(seurat = "data_small/step01_scrna_full_qc.rds",
                gene_sets = "data_small/gene_sets/paper_gene_sets.json"),
  n_epi_cells = ncol(epi), n_patients_nmf = length(obj_list),
  nmf = list(k_grid = K_GRID, nfeatures = 3000, method = "GeneNMF::multiNMF",
             seed = 42, metric = "cosine", weight.explained = 0.5,
             specificity.weight = 5, min.confidence = 0.8),
  sensitivity = list(nmp_grid = NMP_GRID,
                     min_confidence_used = setNames(lapply(mp_runs, `[[`, "min_confidence"), NMP_GRID),
                     n_nonempty_mps = setNames(lapply(mp_runs, function(r) length(r$res$metaprograms.genes)), NMP_GRID)),
  nmp_final = NMP_FINAL,
  mp8_gene_counts = as.list(lengths(mpg)),
  mp8_hallmark_n_terms = nrow(enr_df),
  outputs = c("data_small/step03_epi_seurat.rds",
              "data_small/fig02/sfig02_nmp_sensitivity.tsv",
              "data_small/fig02/fig02_mp_similarity.tsv",
              "data_small/fig02/fig02_mp_genes.tsv",
              "data_small/fig02/fig02_mp_composition.tsv",
              "data_small/fig02/fig02_mp_umap.tsv",
              "data_small/fig02/fig02_mp_ucell_scores.tsv",
              "data_small/fig02/fig02_mp8_enrichment.tsv"),
  session = list(r_version = R.version.string, seurat = as.character(packageVersion("Seurat")),
                 genenmf = as.character(packageVersion("GeneNMF")))))
msg("Step 03 done.")
