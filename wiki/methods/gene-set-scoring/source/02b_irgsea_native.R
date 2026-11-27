#!/usr/bin/env Rscript
## ============================================================================
## pmc13788201 · Step 02b — Native irGSEA::irGSEA.score + irGSEA.integrate
## npj Precis Oncol (2026) 10:452 — SFig. 1A-C (Hallmark, 3 tissue groups) &
##                                  Fig. 2N (CancerSEA 14 states, 5 malig subtypes)
##
## Reuses saved data_small/step01_scrna_full_qc.rds and
## data_small/step04_epi_annotated.rds (WITHOUT re-running Steps 01/04) to run
## native irGSEA scoring + RRA integration preserving true up/down directionality,
## RRA p-values, BH-FDR, and donor collinearity notes.
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(SeuratObject)
  library(Matrix)
  library(irGSEA)
  library(msigdbr)
  library(data.table)
  library(jsonlite)
})

T0 <- Sys.time()

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}

PROJ <- .resolve_paper_root()
DSM  <- file.path(PROJ, "data_small")
FIG1 <- file.path(DSM, "fig01")
FIG2 <- file.path(DSM, "fig02")
RUNS <- file.path(PROJ, "runs")
for (d in c(FIG1, FIG2, RUNS)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

METHODS_HALLMARK <- c("AUCell", "UCell", "singscore", "ssgsea", "JASMINE", "AddModuleScore")
METHODS_CANCERSEA <- c("AUCell", "UCell", "singscore", "ssgsea", "AddModuleScore")

## Build a slim v3-compatible RNA-only Seurat object from a Seurat v5 subset
make_slim_rna <- function(seu, meta_keep) {
  seu <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(seu), error = function(e) seu))
  cts <- LayerData(seu, assay = "RNA", layer = "counts")
  dat <- LayerData(seu, assay = "RNA", layer = "data")
  md  <- seu@meta.data[, intersect(meta_keep, colnames(seu@meta.data)), drop = FALSE]
  ass <- SeuratObject::CreateAssayObject(counts = cts)
  ass <- SeuratObject::SetAssayData(ass, layer = "data", new.data = dat)
  obj <- SeuratObject::CreateSeuratObject(counts = ass, assay = "RNA", meta.data = md)
  DefaultAssay(obj) <- "RNA"
  obj
}

extract_rra_table <- function(res, group_label, donor_note) {
  rra <- as.data.frame(res$RRA)
  if (nrow(rra) == 0L) return(rra)
  rra$padj_BH <- stats::p.adjust(rra$pvalue, method = "BH")
  rra$stratum <- group_label
  rra$donor_collinearity_note <- donor_note
  rra
}

## ============================================================================
## 1. MSigDB Hallmark (50 sets) across 3 tissue strata on full QC scRNA-seq
## ============================================================================
hm <- tryCatch(
  msigdbr::msigdbr(species = "Homo sapiens", collection = "H"),
  error = function(e) msigdbr::msigdbr(species = "Homo sapiens", category = "H")
)
gcol <- if ("gene_symbol" %in% names(hm)) "gene_symbol" else "human_gene_symbol"
hm_sets <- lapply(split(hm[[gcol]], hm$gs_name), unique)
msg("Loaded %d MSigDB Hallmark gene sets", length(hm_sets))

msg("Loading step01_scrna_full_qc.rds...")
full_qc <- readRDS(file.path(DSM, "step01_scrna_full_qc.rds"))
full_qc <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(full_qc), error = function(e) full_qc))

STRATA <- list(
  list(tg = "ANT",        out_rds = file.path(FIG1, "sfig01_irgsea_ant.rds"),
       note = "descriptive; ANT spans 2 donors (P01, P03)"),
  list(tg = "Tumor(LN-)", out_rds = file.path(FIG1, "sfig01_irgsea_ln_neg.rds"),
       note = "descriptive; Tumor(LN-) spans 2 donors (P01, P03)"),
  list(tg = "Tumor(LN+)", out_rds = file.path(FIG1, "sfig01_irgsea_ln_pos.rds"),
       note = "descriptive; Tumor(LN+) has n=1 donor (Patient 02, collinear with patient_id)")
)

sfig1_rra_list <- list()
sfig1_audit <- list()

for (st in STRATA) {
  tg <- st$tg
  cells_tg <- colnames(full_qc)[as.character(full_qc$tissue_group) == tg]
  msg("=== SFig1 irGSEA [%s]: %d cells ===", tg, length(cells_tg))
  sub_raw <- subset(full_qc, cells = cells_tg)
  sub_obj <- make_slim_rna(sub_raw, c("celltype", "tissue_group", "patient_id", "sample_id", "ln_status"))
  sub_obj$celltype <- as.character(sub_obj$celltype)
  Idents(sub_obj) <- "celltype"
  rm(sub_raw); gc(verbose = FALSE)

  hm_use <- lapply(hm_sets, function(g) intersect(g, rownames(sub_obj)))
  hm_use <- hm_use[lengths(hm_use) >= 3L]

  sub_scored <- irGSEA::irGSEA.score(
    object = sub_obj,
    assay = "RNA",
    slot = "data",
    seeds = 42,
    ncores = 1,
    min.cells = 3,
    min.feature = 0,
    custom = TRUE,
    geneset = hm_use,
    msigdb = FALSE,
    minGSSize = 1,
    maxGSSize = 500,
    chunk = TRUE,
    chunk.size = 2000,
    method = METHODS_HALLMARK,
    kcdf = "Gaussian",
    suppressWarning = TRUE
  )
  res_int <- irGSEA::irGSEA.integrate(
    object = sub_scored,
    group.by = "celltype",
    method = METHODS_HALLMARK
  )
  if (!is.null(res_int$RRA) && nrow(res_int$RRA) > 0L) {
    res_int$RRA$padj_BH <- stats::p.adjust(res_int$RRA$pvalue, method = "BH")
  }
  saveRDS(res_int, st$out_rds)
  rra_df <- extract_rra_table(res_int, tg, st$note)
  sfig1_rra_list[[tg]] <- rra_df

  n_up <- sum(rra_df$direction == "up", na.rm = TRUE)
  n_dn <- sum(rra_df$direction == "down", na.rm = TRUE)
  n_sig <- sum(rra_df$pvalue < 0.05, na.rm = TRUE)
  n_sig_bh <- sum(rra_df$padj_BH < 0.05, na.rm = TRUE)
  msg("  [%s] saved %s | RRA rows=%d (up=%d, down=%d, p<0.05=%d, BH<0.05=%d)",
      tg, basename(st$out_rds), nrow(rra_df), n_up, n_dn, n_sig, n_sig_bh)
  sfig1_audit[[tg]] <- list(
    n_cells = ncol(sub_obj),
    n_celltypes = length(unique(sub_obj$celltype)),
    n_gene_sets = length(hm_use),
    methods = METHODS_HALLMARK,
    rra_rows = nrow(rra_df),
    n_up = n_up,
    n_down = n_dn,
    n_rra_p_lt_0.05 = n_sig,
    n_rra_bh_lt_0.05 = n_sig_bh,
    donor_note = st$note,
    rds = basename(st$out_rds)
  )
  rm(sub_obj, sub_scored, res_int); gc(verbose = FALSE)
}
rm(full_qc); gc(verbose = FALSE)

sfig1_rra_all <- do.call(rbind, sfig1_rra_list)
data.table::fwrite(sfig1_rra_all, file.path(FIG1, "sfig01_irgsea_hallmark_rra.tsv"),
                   sep = "\t", quote = FALSE)
msg("wrote sfig01_irgsea_hallmark_rra.tsv (%d rows)", nrow(sfig1_rra_all))

## ============================================================================
## 2. CancerSEA (14 states) across 5 malignant epithelial subtypes (Fig. 2N)
## ============================================================================
msg("=== Fig2 irGSEA [CancerSEA 14 states x 5 malignant subtypes] ===")
epi <- readRDS(file.path(DSM, "step04_epi_annotated.rds"))
malig_cells <- colnames(epi)[as.character(epi$epi_subtype) != "nTFCs"]
malig_raw <- subset(epi, cells = malig_cells)
rm(epi); gc(verbose = FALSE)

malig_obj <- make_slim_rna(malig_raw, c("epi_subtype", "epi_cluster", "tissue_group", "patient_id", "sample_id", "ln_status"))
malig_obj$epi_subtype <- as.character(malig_obj$epi_subtype)
Idents(malig_obj) <- "epi_subtype"
rm(malig_raw); gc(verbose = FALSE)

csea_raw <- jsonlite::read_json(file.path(DSM, "gene_sets", "cancersea_14states.json"), simplifyVector = TRUE)
csea_use <- lapply(csea_raw, function(g) intersect(as.character(g), rownames(malig_obj)))
csea_use <- csea_use[lengths(csea_use) >= 3L]
msg("CancerSEA states mapped: %d across %d malignant cells (%d subtypes)",
    length(csea_use), ncol(malig_obj), length(unique(malig_obj$epi_subtype)))

malig_scored <- irGSEA::irGSEA.score(
  object = malig_obj,
  assay = "RNA",
  slot = "data",
  seeds = 42,
  ncores = 1,
  min.cells = 3,
  min.feature = 0,
  custom = TRUE,
  geneset = csea_use,
  msigdb = FALSE,
  minGSSize = 1,
  maxGSSize = 500,
  chunk = TRUE,
  chunk.size = 2000,
  method = METHODS_CANCERSEA,
  kcdf = "Gaussian",
  suppressWarning = TRUE
)
res_csea <- irGSEA::irGSEA.integrate(
  object = malig_scored,
  group.by = "epi_subtype",
  method = METHODS_CANCERSEA
)
if (!is.null(res_csea$RRA) && nrow(res_csea$RRA) > 0L) {
  res_csea$RRA$padj_BH <- stats::p.adjust(res_csea$RRA$pvalue, method = "BH")
}
saveRDS(res_csea, file.path(FIG2, "fig02_irgsea_cancersea.rds"))

## Verify irGSEA.heatmap renders cleanly on the saved integrate object
hm_check <- tryCatch({
  p <- irGSEA::irGSEA.heatmap(object = res_csea, method = "RRA", top = 14)
  !is.null(p)
}, error = function(e) {
  msg("irGSEA.heatmap check warning: %s", conditionMessage(e))
  FALSE
})

csea_rra <- extract_rra_table(res_csea, "Malignant_Epithelial_5subtypes",
                              "5 malignant epithelial subtypes (excluding nTFCs); descriptive cell-level RRA across 3 donors")
data.table::fwrite(csea_rra, file.path(FIG2, "fig02_irgsea_cancersea_rra.tsv"),
                   sep = "\t", quote = FALSE)
csea_up <- sum(csea_rra$direction == "up", na.rm = TRUE)
csea_dn <- sum(csea_rra$direction == "down", na.rm = TRUE)
csea_sig <- sum(csea_rra$pvalue < 0.05, na.rm = TRUE)
csea_sig_bh <- sum(csea_rra$padj_BH < 0.05, na.rm = TRUE)
msg("  [CancerSEA] saved fig02_irgsea_cancersea.rds | RRA rows=%d (up=%d, down=%d, p<0.05=%d, BH<0.05=%d, heatmap_ok=%s)",
    nrow(csea_rra), csea_up, csea_dn, csea_sig, csea_sig_bh, as.character(hm_check))
rm(malig_obj, malig_scored, res_csea); gc(verbose = FALSE)

## ============================================================================
## 3. Receipt
## ============================================================================
receipt <- list(
  step = "02b_irgsea_native",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = 42L,
  engine = paste0("irGSEA ", as.character(packageVersion("irGSEA")), "::irGSEA.score + irGSEA.integrate"),
  sfig01_hallmark = sfig1_audit,
  fig02_cancersea = list(
    n_cells = length(malig_cells),
    n_states = length(csea_use),
    methods = METHODS_CANCERSEA,
    rra_rows = nrow(csea_rra),
    n_up = csea_up,
    n_down = csea_dn,
    n_rra_p_lt_0.05 = csea_sig,
    n_rra_bh_lt_0.05 = csea_sig_bh,
    irgsea_heatmap_verified = hm_check,
    rds = "fig02_irgsea_cancersea.rds"
  ),
  outputs = c(
    "data_small/fig01/sfig01_irgsea_ant.rds",
    "data_small/fig01/sfig01_irgsea_ln_neg.rds",
    "data_small/fig01/sfig01_irgsea_ln_pos.rds",
    "data_small/fig01/sfig01_irgsea_hallmark_rra.tsv",
    "data_small/fig02/fig02_irgsea_cancersea.rds",
    "data_small/fig02/fig02_irgsea_cancersea_rra.tsv"
  )
)
jsonlite::write_json(receipt, file.path(RUNS, "step02b_irgsea_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
msg("done -> runs/step02b_irgsea_receipt.json")
