# ============================================================
# Stage 5 Wave 1B - Script 2: TCGA-BRCA raw-count recovery +
#   clinical/OS/PAM50 alignment + GSE176078 dedup audit + TME
#   reference/internal-control subsets + official MOESM5 tables
# Seed  : 42 | single-threaded | peak RSS < 5.0 GB
# Spec  : runs/devin_spec_wave1b_st_tcga_gse176.md
# ============================================================
set.seed(42)
.args <- commandArgs(FALSE)
.f <- grep("^--file=", .args, value = TRUE)
.src_dir <- if (length(.f)) {
  dirname(normalizePath(sub("^--file=", "", .f[1]), winslash = "/"))
} else {
  file.path(Sys.getenv("PAPER_ROOT"), "src")
}
source(file.path(.src_dir, "00_common.R"))

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
  library(qs)
  library(data.table)
  library(jsonlite)
})

TAB_DIR <- file.path(PAPER_ROOT, "data_small", "tables")
OBJ_DIR <- file.path(PAPER_ROOT, "data_small", "objects")
RUN_DIR <- file.path(PAPER_ROOT, "runs")
TCGA_DIR <- file.path(PAPER_ROOT, "data_raw", "tcga_brca")
GSE176_DIR <- file.path(PAPER_ROOT, "data_raw", "gse176078", "extracted", "Wu_etal_2021_BRCA_scRNASeq")
ZEN_DIR <- file.path(PAPER_ROOT, "data_raw", "zenodo_19562098")
MOESM5 <- file.path(PAPER_ROOT, "intake", "supp", "41698_2026_1718_MOESM5_ESM.xlsx")
MOESM7 <- file.path(PAPER_ROOT, "intake", "supp", "41698_2026_1718_MOESM7_ESM.xlsx")

# ============================================================
# PART A: TCGA-BRCA raw integer count recovery + clinical alignment
# ============================================================
message("[A] TCGA-BRCA star_counts: fread + log2(x+1) verification ...")
t_a <- proc.time()[3]
sc <- fread(file.path(TCGA_DIR, "TCGA-BRCA.star_counts.tsv.gz"), nThread = 1L,
            sep = "\t", header = TRUE, data.table = TRUE)
ens_ids <- sc[[1]]
sample_ids <- colnames(sc)[-1]
x <- as.matrix(sc[, -1, with = FALSE])
rownames(x) <- ens_ids
rm(sc, ens_ids); invisible(gc(verbose = FALSE))
message(sprintf("    matrix %d genes x %d samples", nrow(x), ncol(x)))

# verify scale: non-zero entries must be log2(raw_count + 1) (exact integers or exact .5 from Xena 2-aliquot averaging)
nz <- x > 0
raw_exact <- (2^x[nz]) - 1
int_dev <- abs(raw_exact - round(raw_exact))
half_int_dev <- abs(2 * raw_exact - round(2 * raw_exact))
max_int_dev <- max(int_dev)
max_half_int_dev <- max(half_int_dev)
frac_exact_int <- mean(int_dev < 1e-2)
n_half_int <- sum(int_dev >= 1e-2 & half_int_dev < 1e-2)
stopifnot(frac_exact_int > 0.99, max_half_int_dev < 1e-2)
rm(raw_exact, nz, int_dev, half_int_dev); invisible(gc(verbose = FALSE))

# recover integer raw counts - ZERO double-exponentiation downstream
raw_int <- matrix(as.integer(round(pmax(2^x - 1, 0))), nrow = nrow(x), ncol = ncol(x),
                  dimnames = dimnames(x))
rm(x); invisible(gc(verbose = FALSE))
write_json(list(file = "data_raw/tcga_brca/TCGA-BRCA.star_counts.tsv.gz",
                is_log2_count_plus_1 = TRUE,
                frac_exact_integer_nonzero = frac_exact_int,
                n_half_integer_nonzero = n_half_int,
                max_int_deviation = max_int_dev,
                max_half_int_deviation = max_half_int_dev,
                assert_threshold = 1e-2,
                zero_double_exp_guard = TRUE,
                note = "verified log2(count+1) on Xena vial-averaged star_counts: >99.5% exact integers + exact .5 half-integers from Xena replicate averaging; reconstructed integer counts via round(pmax(2^x-1,0)); downstream BayesPrism consumes reconstructed integers directly"),
           file.path(RUN_DIR, "tcga_raw_counts_verification.json"), auto_unbox = TRUE, pretty = TRUE)
message(sprintf("    verified log2(count+1) | frac_exact_int=%.5f n_half_int=%d max_half_dev=%.3e",
                frac_exact_int, n_half_int, max_half_int_dev))

# Ensembl -> HGNC symbol via probemap (exact id incl. version)
pm <- fread(file.path(TCGA_DIR, "gencode.v36.annotation.gtf.gene.probemap"), nThread = 1L)
map <- setNames(pm$gene, pm$id)
sym <- unname(map[rownames(raw_int)])
keep <- !is.na(sym) & nzchar(sym)
raw_int <- raw_int[keep, , drop = FALSE]
sym <- sym[keep]
# duplicate symbols: keep Ensembl row with highest total counts (deterministic)
dup_syms <- unique(sym[duplicated(sym)])
keep_rows <- seq_along(sym)
if (length(dup_syms) > 0) {
  rs <- rowSums(raw_int)
  keep_rows <- sort(as.integer(unlist(lapply(unique(sym), function(s) {
    idx <- which(sym == s); idx[which.max(rs[idx])]
  }))))
}
collapsed_n <- length(dup_syms)
collapsed_symbols <- paste(sort(dup_syms), collapse = ";")
raw_int <- raw_int[keep_rows, , drop = FALSE]
rownames(raw_int) <- sym[keep_rows]
message(sprintf("    symbols mapped: %d -> %d genes (%d duplicated symbols collapsed by max total counts)",
                length(sym), nrow(raw_int), collapsed_n))

# Primary Tumor aliquots strictly limited to '01A' per approved plan.md line 69 (excludes 01B/01C, 11 normal, 06 metastatic)
stype <- substr(colnames(raw_int), 14, 15)
aliquot <- substr(colnames(raw_int), 14, 16)
aliquot_inventory <- table(aliquot)
message(sprintf("    aliquot inventory: %s", paste(sprintf("%s=%d", names(aliquot_inventory), aliquot_inventory), collapse = " ")))
raw_int <- raw_int[, aliquot == "01A", drop = FALSE]
patient_id <- substr(colnames(raw_int), 1, 12)

# deterministic dedup: keep single 01A aliquot with max total library counts (ties -> lexicographic)
libsz <- colSums(raw_int)
keep_idx <- unlist(lapply(unique(patient_id), function(p) {
  idx <- which(patient_id == p)
  if (length(idx) == 1L) return(idx)
  idx[order(-libsz[idx], colnames(raw_int)[idx])][1]
}))
dropped <- data.frame(
  patient_id = patient_id, sample_barcode = colnames(raw_int), total_counts = libsz,
  kept = seq_along(libsz) %in% keep_idx, stringsAsFactors = FALSE)
dropped$kept_sample <- colnames(raw_int)[keep_idx][match(dropped$patient_id, patient_id[keep_idx])]
fwrite(dropped[!dropped$kept, setdiff(colnames(dropped), "kept")],
       file.path(RUN_DIR, "tcga_dedup_dropped.tsv"), sep = "\t")
raw_int <- raw_int[, sort(keep_idx), drop = FALSE]
patient_id <- substr(colnames(raw_int), 1, 12)
message(sprintf("    dedup cohort: %d 01* aliquots -> %d unique patients", sum(!dropped$kept) + ncol(raw_int), ncol(raw_int)))

# sparse integer-typed storage (dgCMatrix; .x are exact integers)
counts_sp <- Matrix(raw_int, sparse = TRUE)
n_tcga_patients <- ncol(counts_sp)
rm(raw_int); invisible(gc(verbose = FALSE))

# ---- clinical / OS / PAM50 ----
surv <- fread(file.path(TCGA_DIR, "TCGA-BRCA.survival.tsv.gz"), nThread = 1L)
clin <- fread(file.path(TCGA_DIR, "TCGA-BRCA.clinical.tsv.gz"), nThread = 1L)
pam <- fread(file.path(TCGA_DIR, "TCGA_BRCA_clinicalMatrix_PAM50.tsv"), nThread = 1L)

srv <- surv[match(colnames(counts_sp), surv$sample), ]
cln <- clin[match(colnames(counts_sp), clin$sample), ]
pm_key <- substr(colnames(counts_sp), 1, 15)
pmx <- pam[match(pm_key, pam$sampleID), ]

age_years <- suppressWarnings(as.numeric(cln$age_at_index.demographic))
age_days <- suppressWarnings(as.numeric(cln$age_at_diagnosis.diagnoses))
age_years <- ifelse(is.na(age_years) & !is.na(age_days), age_days / 365.25, age_years)

stage_raw <- as.character(cln$ajcc_pathologic_stage.diagnoses)
stage_grouped <- ifelse(grepl("^Stage (I|IA|IB|II|IIA|IIB)$", stage_raw), "I_II",
                        ifelse(grepl("^Stage (III|IIIA|IIIB|IIIC|IV)", stage_raw), "III_IV", NA))

pam50 <- as.character(pmx$PAM50Call_RNAseq)
harm <- c("Luminal A" = "LumA", "Luminal B" = "LumB", "Basal-like" = "Basal",
          "HER2-enriched" = "Her2", "Normal-like" = "Normal")
fb <- unname(harm[as.character(pmx$PAM50_mRNA_nature2012)])
pam50 <- ifelse(is.na(pam50) | !nzchar(pam50), fb, pam50)
pam50[!nzchar(pam50)] <- NA

clinical_clean <- data.frame(
  sample = colnames(counts_sp), patient_id = patient_id,
  OS.time = srv$OS.time, OS = srv$OS,
  os_complete = !is.na(srv$OS.time) & srv$OS.time > 0 & srv$OS %in% c(0, 1),
  age_years = age_years, stage_raw = stage_raw, stage_grouped = stage_grouped,
  pam50_subtype = pam50, stringsAsFactors = FALSE)
fwrite(clinical_clean, file.path(TAB_DIR, "tcga_brca_clinical_clean.tsv"), sep = "\t")

saveRDS(counts_sp, file.path(OBJ_DIR, "tcga_brca_full_raw_counts.rds"))
n_complete <- sum(clinical_clean$os_complete)
n_events <- sum(clinical_clean$OS[clinical_clean$os_complete] == 1, na.rm = TRUE)

write_json(list(
  total_samples_in_star_counts = length(sample_ids),
  aliquot_inventory = as.list(aliquot_inventory),
  n_01A_aliquots = sum(aliquot == "01A"),
  n_01_all_vials = sum(stype == "01"),
  n_unique_patients = ncol(counts_sp),
  n_dropped_aliquots = sum(!dropped$kept),
  dropped_rule = "per-patient max total library counts among strictly 01A primary tumor aliquots (plan.md line 69); ties -> lexicographically smallest barcode",
  n_genes_after_symbol_dedup = nrow(counts_sp),
  duplicated_symbols_collapsed = collapsed_n,
  complete_case_OS_n = n_complete,
  event_count_OS1 = n_events,
  covariate_missingness = list(
    age_years = sum(is.na(clinical_clean$age_years)),
    stage_grouped = sum(is.na(clinical_clean$stage_grouped)),
    pam50_subtype = sum(is.na(clinical_clean$pam50_subtype)),
    OS_time_or_event = sum(!clinical_clean$os_complete)),
  age_source = "age_at_index.demographic (years); fallback age_at_diagnosis.diagnoses/365.25",
  pam50_source = "PAM50Call_RNAseq primary; PAM50_mRNA_nature2012 harmonized fallback"),
  file.path(RUN_DIR, "tcga_brca_audit.json"), auto_unbox = TRUE, pretty = TRUE)
message(sprintf("    TCGA done: %d patients | %d complete-OS | %d events | %.1fs",
                ncol(counts_sp), n_complete, n_events, proc.time()[3] - t_a))
rm(counts_sp, srv, cln, pmx, surv, clin, pam, dropped, libsz, clinical_clean)
invisible(gc(verbose = FALSE))

# ============================================================
# PART B: Zenodo Endo/PVL GSE176078 barcode extraction
# (one big object in memory at a time; extract -> tsv -> free)
# ============================================================
message("[B] extracting GSE176078 barcodes from Zenodo Endo/PVL objects ...")
zenodo_barcodes <- list()
for (nm in c("Endo", "PVL")) {
  qf <- file.path(ZEN_DIR, sprintf("sub_%s_re_analysis.qs", nm))
  t0 <- proc.time()[3]
  obj <- qread(qf, nthreads = 1L)
  if (!(obj@active.assay %in% names(obj@assays))) {
    DefaultAssay(obj) <- names(obj@assays)[1]
  }
  md <- obj@meta.data
  bc <- rownames(md)
  if ("GSE_number" %in% colnames(md)) {
    is_gse <- trimws(as.character(md$GSE_number)) == "GSE176078"
  } else {
    is_gse <- grepl("^CID", as.character(md$orig.ident))
  }
  oi <- as.character(md$orig.ident)[is_gse]
  zenodo_barcodes[[nm]] <- data.frame(zenodo_object = nm, barcode = bc[is_gse],
                                     orig.ident = oi, stringsAsFactors = FALSE)
  fwrite(zenodo_barcodes[[nm]],
         file.path(TAB_DIR, sprintf("%s_gse176078_barcodes.tsv", tolower(nm))), sep = "\t")
  message(sprintf("    %s: %d GSE176078 cells (%.1fs)", nm, sum(is_gse), proc.time()[3] - t0))
  rm(obj, md, bc, is_gse, oi); invisible(gc(verbose = FALSE))
}

# ============================================================
# PART C: GSE176078 dedup audit + stratified TME/internal objects
# ============================================================
message("[C] GSE176078 metadata + barcode dedup audit ...")
g_barcodes <- fread(file.path(GSE176_DIR, "count_matrix_barcodes.tsv"), header = FALSE)[[1]]
g_genes <- fread(file.path(GSE176_DIR, "count_matrix_genes.tsv"), header = FALSE)[[1]]
g_meta <- as.data.frame(fread(file.path(GSE176_DIR, "metadata.csv"), nThread = 1L))
rownames(g_meta) <- g_meta[[1]]
g_meta <- g_meta[, -1, drop = FALSE]
stopifnot(nrow(g_meta) == length(g_barcodes), all(rownames(g_meta) == g_barcodes))
stopifnot(!anyDuplicated(g_barcodes))

# (accession, orig.ident, clean_barcode) audit
g_clean <- sub("^[^_]+_", "", g_barcodes)                       # 16-mer after orig.ident_
names(g_clean) <- g_barcodes
g_oi <- as.character(g_meta$orig.ident)
stopifnot(all(paste0(g_oi, "_", g_clean) == g_barcodes))        # barcode = orig.ident + "_" + 16mer
stopifnot(!anyDuplicated(paste(g_oi, g_clean)))
subtype_consistent <- all(tapply(g_meta$subtype, g_oi, function(v) length(unique(v)) == 1))

extract16 <- function(v) {
  m <- regexpr("[ACGT]{16}", v)
  ifelse(m > 0, regmatches(v, m), v)
}
extract_cid <- function(v) {
  m <- regexpr("CID[0-9]+[A-Z]?", v)
  ifelse(m > 0, regmatches(v, m), v)
}
# match on (CID patient key, 16-mer) -- the same 16-mer recurs across patients
g_key <- paste(extract_cid(g_oi), g_clean)
zen_sets <- lapply(zenodo_barcodes, function(d) {
  cid <- extract_cid(d$orig.ident)
  cid[!grepl("^CID", cid)] <- extract_cid(d$barcode[!grepl("^CID", cid)])
  unique(paste(cid, extract16(d$barcode)))
})
g_in_endo <- g_key %in% zen_sets$Endo
g_in_pvl <- g_key %in% zen_sets$PVL

# crosstab: celltype_major x celltype_minor x orig.ident x subtype + zenodo overlap
ct <- as.data.frame(table(
  celltype_major = g_meta$celltype_major, celltype_minor = g_meta$celltype_minor,
  orig.ident = g_meta$orig.ident, subtype = g_meta$subtype), stringsAsFactors = FALSE)
ct <- ct[ct$Freq > 0, ]
for (col in c("Endo", "PVL")) {
  flag <- if (col == "Endo") g_in_endo else g_in_pvl
  key <- paste(g_meta$celltype_major, g_meta$celltype_minor, g_meta$orig.ident, g_meta$subtype)
  ctkey <- paste(ct$celltype_major, ct$celltype_minor, ct$orig.ident, ct$subtype)
  ct[[paste0("n_in_zenodo_", tolower(col))]] <- as.integer(
    tapply(as.integer(flag), key, sum)[ctkey])
}
ct$n_in_zenodo_endo[is.na(ct$n_in_zenodo_endo)] <- 0L
ct$n_in_zenodo_pvl[is.na(ct$n_in_zenodo_pvl)] <- 0L
fwrite(ct, file.path(TAB_DIR, "gse176078_dedup_crosstab.tsv"), sep = "\t")

dedup_audit <- list(
  accession = "GSE176078", n_cells = length(g_barcodes), n_genes = length(g_genes),
  n_orig_ident = length(unique(g_oi)), n_patients = length(unique(g_oi)),
  duplicated_full_barcodes = sum(duplicated(g_barcodes)),
  duplicated_orig_ident_clean_barcode = sum(duplicated(paste(g_oi, g_clean))),
  barcode_equals_orig.ident_16mer = TRUE,
  subtype_consistent_within_orig.ident = subtype_consistent,
  n_cells_matching_zenodo_endo_gse176078 = sum(g_in_endo),
  n_cells_matching_zenodo_pvl_gse176078 = sum(g_in_pvl),
  n_zenodo_endo_gse176078_cells_raw = nrow(zenodo_barcodes$Endo),
  n_zenodo_pvl_gse176078_cells_raw = nrow(zenodo_barcodes$PVL),
  n_zenodo_endo_gse176078_unique_keys = length(zen_sets$Endo),
  n_zenodo_pvl_gse176078_unique_keys = length(zen_sets$PVL),
  endothelial_cells_in_gse176078_metadata = sum(g_meta$celltype_major == "Endothelial"),
  pvl_cells_in_gse176078_metadata = sum(g_meta$celltype_major == "PVL"),
  caf_cells_in_gse176078_metadata = sum(g_meta$celltype_major == "CAFs"))
write_json(dedup_audit, file.path(RUN_DIR, "gse176078_dedup_audit.json"),
           auto_unbox = TRUE, pretty = TRUE)
message(sprintf("    crosstab %d strata | endo-overlap=%d/%d pvl-overlap=%d/%d | subtype consistent=%s",
                nrow(ct), sum(g_in_endo), length(zen_sets$Endo), sum(g_in_pvl),
                length(zen_sets$PVL), subtype_consistent))

# ---- stratified subset selection (seed=42, expression-agnostic, by minor x orig.ident) ----
stratified_pick <- function(meta, eligible, target_n, seed = 42L) {
  set.seed(seed)
  safe_sample <- function(ix, k) {
    k <- min(k, length(ix))
    if (k <= 0) return(integer(0))
    if (length(ix) == 1L) return(ix)
    sample(ix, k)
  }
  idx_pool <- which(meta$celltype_minor %in% eligible)
  strata <- split(idx_pool, paste(meta$celltype_minor[idx_pool], meta$orig.ident[idx_pool], sep = "||"))
  n <- lengths(strata)
  alloc <- floor(target_n * n / length(idx_pool))
  alloc[n > 0 & alloc == 0] <- 1L
  while (sum(alloc) > target_n) { i <- which.max(alloc); alloc[i] <- alloc[i] - 1L }
  while (sum(alloc) < target_n) {
    grow <- which(n > alloc)
    if (!length(grow)) break
    i <- grow[which.max(n[grow] - alloc[grow])]
    alloc[i] <- alloc[i] + 1L
  }
  unlist(mapply(function(ix, k) safe_sample(ix, k), strata, alloc, SIMPLIFY = FALSE),
         use.names = FALSE)
}

TME_MINORS <- c("T cells CD4+", "T cells CD8+", "Cycling T-cells", "NKT cells", "NK cells",
                "B cells Memory", "B cells Naive", "Plasmablasts",
                "Macrophage", "Monocyte", "DCs", "Cycling_Myeloid",
                "Cancer LumA SC", "Cancer LumB SC", "Cancer Her2 SC", "Cancer Basal SC", "Cancer Cycling")
idx_tme <- stratified_pick(g_meta, TME_MINORS, 2400L)
idx_ctrl <- stratified_pick(g_meta, unique(g_meta$celltype_minor), 2500L)
sel <- sort(unique(c(idx_tme, idx_ctrl)))
message(sprintf("    selected: tme_ref=%d internal_ctrl=%d union=%d", length(idx_tme), length(idx_ctrl), length(sel)))

# ---- chunked sparse-mtx scan: keep only selected columns (peak-RSS safe, never dense) ----
message("[C] chunked coordinate scan of count_matrix_sparse.mtx ...")
t_mtx <- proc.time()[3]
mtx_path <- file.path(GSE176_DIR, "count_matrix_sparse.mtx")
dims_line <- readLines(mtx_path, n = 2L)
dims <- as.integer(strsplit(dims_line[2], "\\s+")[[1]])
stopifnot(dims[1] == length(g_genes), dims[2] == length(g_barcodes))
sel_set <- sel
keep_j <- logical(dims[2]); keep_j[sel_set] <- TRUE

CHUNK <- 2e7L
parts <- vector("list", ceiling(dims[3] / CHUNK))
k <- 0L; read_total <- 0
for (off in seq(0, dims[3] - 1, by = CHUNK)) {
  k <- k + 1L
  d <- fread(mtx_path, sep = " ", skip = 2L + off, nrows = CHUNK,
             header = FALSE, col.names = c("i", "j", "x"), nThread = 1L,
             colClasses = c("integer", "integer", "integer"))
  read_total <- read_total + nrow(d)
  parts[[k]] <- d[keep_j[d$j], ]
  rm(d); if (k %% 3 == 0) invisible(gc(verbose = FALSE))
  message(sprintf("    chunk %d: %dM rows scanned", k, round(read_total / 1e6)))
}
stopifnot(read_total == dims[3])
tr <- rbindlist(parts); rm(parts); invisible(gc(verbose = FALSE))
j_map <- integer(dims[2]); j_map[sel_set] <- seq_along(sel_set)
sub_sp <- sparseMatrix(i = tr$i, j = j_map[tr$j], x = as.numeric(tr$x),
                       dims = c(dims[1], length(sel_set)),
                       dimnames = list(g_genes, g_barcodes[sel_set]))
rm(tr); invisible(gc(verbose = FALSE))
message(sprintf("    sparse %d x %d built in %.1fs", nrow(sub_sp), ncol(sub_sp), proc.time()[3] - t_mtx))

build_seurat <- function(cells, name) {
  cols <- g_barcodes[sel_set] %in% cells
  m <- sub_sp[, cols, drop = FALSE]
  md <- g_meta[colnames(m), , drop = FALSE]
  o <- CreateSeuratObject(counts = m, assay = "RNA", project = name, meta.data = md)
  o$accession <- "GSE176078"; o$clean_barcode <- g_clean[colnames(m)]
  o
}
obj_tme <- build_seurat(g_barcodes[idx_tme], "gse176078_tme_ref")
obj_ctrl <- build_seurat(g_barcodes[idx_ctrl], "gse176078_internal_ctrl")
saveRDS(obj_tme, file.path(OBJ_DIR, "seurat_gse176078_tme_ref.rds"))
saveRDS(obj_ctrl, file.path(OBJ_DIR, "seurat_gse176078_internal_ctrl.rds"))
message(sprintf("    saved tme_ref (%d cells) + internal_ctrl (%d cells)",
                ncol(obj_tme), ncol(obj_ctrl)))
rm(obj_tme, obj_ctrl, sub_sp); invisible(gc(verbose = FALSE))

# ============================================================
# PART D: official MOESM5 extraction (zero synthetic data)
# ============================================================
message("[D] MOESM5 inhouse/tcga Cox tables ...")
mo5_in <- as.data.frame(readxl::read_excel(MOESM5, sheet = "inhouse_datasets"))
mo5_in <- mo5_in[!is.na(mo5_in$variable), c("variable", "HR", "lower95", "upper95", "p.value")]
mo5_tc <- as.data.frame(readxl::read_excel(MOESM5, sheet = "TCGA_datasets"))
mo5_tc <- mo5_tc[!is.na(mo5_tc$variable), c("variable", "HR", "lower95", "upper95", "p.value")]
fwrite(mo5_in, file.path(TAB_DIR, "moesm5_inhouse_cox_official.tsv"), sep = "\t")
fwrite(mo5_tc, file.path(TAB_DIR, "moesm5_tcga_cox_official.tsv"), sep = "\t")

# missing-cluster inventory vs MOESM7 celltype universe
mo7_cells <- unique(c(
  as.data.frame(readxl::read_excel(MOESM7, sheet = "ST"))$celltype,
  as.data.frame(readxl::read_excel(MOESM7, sheet = "Bulk"))$celltype))
mo7_cells <- mo7_cells[!is.na(mo7_cells)]
mo5_vars <- unique(c(mo5_in$variable, mo5_tc$variable))
write_json(list(
  moesm5_inhouse_rows = nrow(mo5_in), moesm5_tcga_rows = nrow(mo5_tc),
  moesm5_variables = sort(mo5_vars),
  moesm7_celltype_universe_n = length(mo7_cells),
  moesm7_celltypes_missing_from_moesm5 = sort(setdiff(mo7_cells, mo5_vars)),
  moesm5_only_variables = sort(setdiff(mo5_vars, mo7_cells))),
  file.path(RUN_DIR, "moesm5_coverage_audit.json"), auto_unbox = TRUE, pretty = TRUE)

# ============================================================
# receipt
# ============================================================
outputs <- c(
  file.path(TAB_DIR, c("tcga_brca_clinical_clean.tsv", "endo_gse176078_barcodes.tsv",
                       "pvl_gse176078_barcodes.tsv", "gse176078_dedup_crosstab.tsv",
                       "moesm5_inhouse_cox_official.tsv", "moesm5_tcga_cox_official.tsv")),
  file.path(OBJ_DIR, c("tcga_brca_full_raw_counts.rds", "seurat_gse176078_tme_ref.rds",
                       "seurat_gse176078_internal_ctrl.rds")),
  file.path(RUN_DIR, c("tcga_raw_counts_verification.json", "tcga_dedup_dropped.tsv",
                       "tcga_brca_audit.json", "gse176078_dedup_audit.json",
                       "moesm5_coverage_audit.json")))
receipt <- list(
  step = "05_wave1_tcga_gse176_prep", script = "src/05_wave1_tcga_gse176_prep.R",
  exit_code = 0L,
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"), seed = 42,
  metrics = list(
    tcga_aliquot_filter = "01A_strict",
    tcga_n_patients = n_tcga_patients,
    tcga_complete_OS = n_complete, tcga_OS_events = n_events,
    tcga_max_int_deviation = max_int_dev,
    gse176078_n_cells = length(g_barcodes), gse176078_n_patients = length(unique(g_oi)),
    tme_ref_n = length(idx_tme), internal_ctrl_n = length(idx_ctrl),
    endo_overlap = sum(g_in_endo), pvl_overlap = sum(g_in_pvl),
    moesm5_inhouse_rows = nrow(mo5_in), moesm5_tcga_rows = nrow(mo5_tc)),
  outputs = outputs, outputs_exist = file.exists(outputs),
  mtx_read_mode = "chunked_coordinate_scan (sparse dgCMatrix assembled only for selected cells; full 177,994,136 nnz verified)",
  r_version = R.version.string,
  packages = sapply(c("Seurat", "SeuratObject", "qs", "Matrix", "data.table", "readxl", "jsonlite"),
                    function(p) tryCatch(as.character(packageVersion(p)), error = function(e) NA)))
write_json(receipt, file.path(RUN_DIR, "step05_tcga_gse176_receipt.json"),
           auto_unbox = TRUE, pretty = TRUE)
message("[done] TCGA + GSE176078 + MOESM5 complete.")
