#!/usr/bin/env Rscript
## ============================================================================
## pmc13788201 · Step 08b — Complete SFig. 6 clinical & mutation tracks
## npj Precis Oncol (2026) 10:452 — Supplementary Fig. 6
##
## Reuses Step 08 cleaned bulk matrices, cBioPortal somatic mutations, and
## TCGA clinical table (WITHOUT re-running Step 08 survival/Meta-PTC/Step 09)
## to export:
##   1. data_small/fig05/sfig06_substitution_counts.tsv
##      Per-patient Transition / Transversion / Indels_other counts &
##      proportions across all 505 primary tumor patients in SFig. 6.
##   2. data_small/fig05/sfig06_tcga_oncoplot_cancersea.tsv (updated in place)
##      Preserves exact 505 rows, patient order, and all existing columns,
##      appending/updating:
##        - TM4SF1_Malig_score (TCGA-only ssGSEA on identical tg_common scale)
##        - pM (M0 / M1 / MX harmonized from tcga_clinical_merged.tsv)
##   3. runs/step08b_sfig06_tracks_receipt.json
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(GSVA)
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
DS   <- file.path(PROJ, "data_small")
BULK <- file.path(DS, "bulk_clean")
FIG5 <- file.path(DS, "fig05")
RUNS <- file.path(PROJ, "runs")
dir.create(FIG5, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS, recursive = TRUE, showWarnings = FALSE)

msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
write_tsv <- function(x, path) {
  data.table::fwrite(as.data.frame(x), file = path, sep = "\t", quote = FALSE)
  msg("wrote %s (%d rows x %d cols)", basename(path), nrow(x), ncol(x))
}

read_gene_table <- function(path) {
  d <- data.table::fread(path)
  gcol <- intersect(c("feature", "gene", "Gene", "symbol"), names(d))[1]
  if (is.na(gcol)) gcol <- names(d)[1]
  unique(as.character(d[[gcol]]))
}

read_expr_gz <- function(path) {
  d <- data.table::fread(path)
  m <- as.matrix(d[, -1])
  rownames(m) <- as.character(d[[1]])
  m
}

## 1. Load existing SFig. 6 table & clinical table
sfig6_path <- file.path(FIG5, "sfig06_tcga_oncoplot_cancersea.tsv")
stopifnot(file.exists(sfig6_path))
sfig6 <- as.data.frame(data.table::fread(sfig6_path))
n_pat <- nrow(sfig6)
orig_cols <- names(sfig6)
orig_pat_order <- sfig6$patient_id
orig_smp_order <- sfig6$sample_id
msg("Loaded existing sfig06 table: %d patients x %d cols", n_pat, ncol(sfig6))

clin <- as.data.frame(data.table::fread(file.path(BULK, "tcga_clinical_merged.tsv")))

## 2. Compute TCGA-only ssGSEA for TM4SF1_Malig (and cross-check SPP1_TAM)
tcga_expr <- read_expr_gz(file.path(BULK, "tcga_expr_log2.tsv.gz"))
gtex_genes <- as.character(data.table::fread(
  file.path(BULK, "gtex_thyroid_expr_log2.tsv.gz"), select = 1L)[[1]])
tg_common <- intersect(rownames(tcga_expr), gtex_genes)

spp1_genes <- read_gene_table(file.path(DS, "markers_spp1_tam_top300.tsv"))
tm4_genes  <- read_gene_table(file.path(DS, "markers_tm4sf1_malig_top300.tsv"))
sets_tg <- list(
  SPP1_TAM     = intersect(spp1_genes, tg_common),
  TM4SF1_Malig = intersect(tm4_genes, tg_common)
)
msg("Computing TCGA-only ssGSEA on %d common genes (SPP1=%d, TM4SF1=%d)",
    length(tg_common), length(sets_tg$SPP1_TAM), length(sets_tg$TM4SF1_Malig))
tcga_scores <- GSVA::gsva(
  GSVA::ssgseaParam(
    exprData = tcga_expr[tg_common, , drop = FALSE],
    geneSets = sets_tg
  ),
  verbose = FALSE
)
rm(tcga_expr); gc(verbose = FALSE)

spp1_recheck <- as.numeric(tcga_scores["SPP1_TAM", sfig6$sample_id])
spp1_max_diff <- max(abs(sfig6$SPP1_TAM_score - spp1_recheck), na.rm = TRUE)
msg("SPP1_TAM_score cross-check max_abs_diff = %.3e", spp1_max_diff)
stopifnot(is.finite(spp1_max_diff), spp1_max_diff < 1e-10)

tm4_score <- as.numeric(tcga_scores["TM4SF1_Malig", sfig6$sample_id])
stopifnot(length(tm4_score) == n_pat, all(is.finite(tm4_score)))

## 3. Extract & harmonize pM track from clinical table
cli_idx <- match(sfig6$sample_id, clin$sample_id)
stopifnot(!any(is.na(cli_idx)))
pm_raw <- as.character(clin$pM[cli_idx])
pm_clean <- trimws(pm_raw)
pm_clean[is.na(pm_clean) | !nzchar(pm_clean) | pm_clean %in% c("NA", "[Not Available]", "[Unknown]")] <- "MX"
pm_clean[grepl("^M0", pm_clean, ignore.case = TRUE)] <- "M0"
pm_clean[grepl("^M1", pm_clean, ignore.case = TRUE)] <- "M1"
pm_clean[grepl("^MX", pm_clean, ignore.case = TRUE)] <- "MX"
pm_raw_non_missing <- sum(!is.na(pm_raw) & nzchar(trimws(pm_raw)))

## Update sfig6 without altering existing column order or values
sfig6$TM4SF1_Malig_score <- tm4_score
sfig6$pM <- pm_clean
stopifnot(
  nrow(sfig6) == n_pat,
  identical(sfig6$patient_id, orig_pat_order),
  identical(sfig6$sample_id, orig_smp_order),
  all(orig_cols %in% names(sfig6)),
  !any(is.infinite(as.matrix(sfig6[, vapply(sfig6, is.numeric, logical(1)), drop = FALSE])))
)
write_tsv(sfig6, sfig6_path)

## 4. Per-patient substitution spectrum (Transition / Transversion / Indels_other)
muts <- jsonlite::fromJSON(
  file.path(PROJ, "data_raw", "tcga_gtex", "cbio_mutations.json"),
  simplifyDataFrame = TRUE
)
muts <- muts[muts$patientId %in% sfig6$patient_id, , drop = FALSE]
vt <- toupper(trimws(as.character(muts$variantType)))
ra <- toupper(trimws(as.character(muts$referenceAllele)))
va <- toupper(trimws(as.character(muts$variantAllele)))
pair <- paste0(ra, ">", va)

is_ti <- (vt == "SNP") & (pair %in% c("A>G", "G>A", "C>T", "T>C"))
is_tv <- (vt == "SNP") & (pair %in% c("A>C", "C>A", "A>T", "T>A", "G>C", "C>G", "G>T", "T>G"))
muts$sub_class <- ifelse(is_ti, "Transition",
                  ifelse(is_tv, "Transversion", "Indels_other"))

sub_rows <- lapply(seq_len(n_pat), function(i) {
  pid <- sfig6$patient_id[i]
  sid <- sfig6$sample_id[i]
  m <- muts[muts$patientId == pid, , drop = FALSE]
  n_tot <- nrow(m)
  n_ti  <- sum(m$sub_class == "Transition")
  n_tv  <- sum(m$sub_class == "Transversion")
  n_ind <- sum(m$sub_class == "Indels_other")
  stopifnot(n_ti + n_tv + n_ind == n_tot)
  p_ti  <- if (n_tot > 0L) n_ti / n_tot else 0
  p_tv  <- if (n_tot > 0L) n_tv / n_tot else 0
  p_ind <- if (n_tot > 0L) n_ind / n_tot else 0
  mp <- paste0(toupper(m$referenceAllele), ">", toupper(m$variantAllele))
  mvt <- toupper(m$variantType)
  data.frame(
    patient_id = pid,
    sample_id = sid,
    total_mutations = n_tot,
    Transition = n_ti,
    Transversion = n_tv,
    Indels_other = n_ind,
    prop_Transition = p_ti,
    prop_Transversion = p_tv,
    prop_Indels_other = p_ind,
    Ti_CtoT_GtoA = sum(mvt == "SNP" & mp %in% c("C>T", "G>A")),
    Ti_TtoC_AtoG = sum(mvt == "SNP" & mp %in% c("T>C", "A>G")),
    Tv_CtoA_GtoT = sum(mvt == "SNP" & mp %in% c("C>A", "G>T")),
    Tv_CtoG_GtoC = sum(mvt == "SNP" & mp %in% c("C>G", "G>C")),
    Tv_TtoA_AtoT = sum(mvt == "SNP" & mp %in% c("T>A", "A>T")),
    Tv_TtoG_AtoC = sum(mvt == "SNP" & mp %in% c("T>G", "A>C")),
    stringsAsFactors = FALSE
  )
})
sub_df <- do.call(rbind, sub_rows)
num_cols <- vapply(sub_df, is.numeric, logical(1))
stopifnot(
  nrow(sub_df) == n_pat,
  identical(sub_df$patient_id, orig_pat_order),
  !any(is.na(sub_df[, num_cols, drop = FALSE])),
  !any(is.infinite(as.matrix(sub_df[, num_cols, drop = FALSE])))
)
sub_path <- file.path(FIG5, "sfig06_substitution_counts.tsv")
write_tsv(sub_df, sub_path)

## 5. Receipt
pm_tab <- as.list(table(sfig6$pM))
receipt <- list(
  step = "08b_sfig06_complete_tracks",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = 42L,
  n_patients = n_pat,
  spp1_tam_recheck_max_abs_diff = spp1_max_diff,
  tracks = list(
    TM4SF1_Malig_score = list(
      non_missing = sum(is.finite(sfig6$TM4SF1_Malig_score)),
      coverage = sum(is.finite(sfig6$TM4SF1_Malig_score)) / n_pat,
      range = range(sfig6$TM4SF1_Malig_score),
      median = median(sfig6$TM4SF1_Malig_score)
    ),
    pM = list(
      raw_non_missing = pm_raw_non_missing,
      raw_coverage = pm_raw_non_missing / n_pat,
      harmonized_non_missing = sum(!is.na(sfig6$pM) & nzchar(sfig6$pM)),
      harmonized_counts = pm_tab,
      note = "1 raw NA pM value harmonized to MX so track has 100% discrete M0/M1/MX coverage"
    ),
    substitution_counts = list(
      patients_in_table = nrow(sub_df),
      patients_with_ge1_mutation = sum(sub_df$total_mutations > 0),
      patients_with_0_mutations = sum(sub_df$total_mutations == 0),
      total_mutations_sum = sum(sub_df$total_mutations),
      total_Transition = sum(sub_df$Transition),
      total_Transversion = sum(sub_df$Transversion),
      total_Indels_other = sum(sub_df$Indels_other),
      zero_na_zero_inf = TRUE
    )
  ),
  outputs = c(
    "data_small/fig05/sfig06_substitution_counts.tsv",
    "data_small/fig05/sfig06_tcga_oncoplot_cancersea.tsv"
  )
)
jsonlite::write_json(receipt, file.path(RUNS, "step08b_sfig06_tracks_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
msg("done -> runs/step08b_sfig06_tracks_receipt.json")
