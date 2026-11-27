#!/usr/bin/env Rscript
## ============================================================================
## pmc13788201 · Step 07b — Native phenoptr::find_nearest_distance spatial NN
## npj Precis Oncol (2026) 10:452 — Fig. 4J-K
##
## Reuses saved data_small/fig04/fig04_spatial_spots.tsv and per-slice Visium
## scalefactors (WITHOUT re-running SCTransform or RCTD) to compute nearest-
## neighbor distances natively with phenoptr::find_nearest_distance() under
## BOTH modes (cross_spot_exclude_self & including_same_spot) and reconcile
## row-by-row against Step 07's FNN::get.knnx results.
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)
options(use.rtree.if.available = FALSE)

suppressPackageStartupMessages({
  library(phenoptr)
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

PROJ     <- .resolve_paper_root()
RAW_DIR  <- file.path(PROJ, "data_raw", "spatial")
FIG04    <- file.path(PROJ, "data_small", "fig04")
RUNS     <- file.path(PROJ, "runs")
dir.create(FIG04, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS, recursive = TRUE, showWarnings = FALSE)

SPOT_DIAMETER_UM <- 55
SAMPLES <- data.frame(
  gsm       = c("GSM7980864", "GSM7980865", "GSM7980866", "GSM7980867"),
  sample_id = c("PTC_1", "PTC_2", "PTC_3", "PTC_4"),
  ln_status = c("PTC(LN-)", "PTC(LN-)", "PTC(LN-)", "PTC(LN+)"),
  stringsAsFactors = FALSE
)

msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

get_um_per_px <- function(gsm, sample_id) {
  sf_path <- file.path(RAW_DIR, gsm, paste0(gsm, "_", gsub("_", "-", sample_id), "_visium_scalefactors_json.json.gz"))
  stopifnot(file.exists(sf_path))
  con <- gzfile(sf_path, open = "rt")
  on.exit(close(con), add = TRUE)
  sf <- jsonlite::fromJSON(paste(readLines(con, warn = FALSE), collapse = "\n"))
  SPOT_DIAMETER_UM / sf$spot_diameter_fullres
}

spots <- as.data.frame(data.table::fread(file.path(FIG04, "fig04_spatial_spots.tsv")))
fnn_nn <- as.data.frame(data.table::fread(file.path(FIG04, "fig04_spatial_nn_distances.tsv")))
msg("Loaded %d spots and %d Step-07 FNN NN rows", nrow(spots), nrow(fnn_nn))

phenoptr_rows <- list()
slice_um_px <- list()

for (i in seq_len(nrow(SAMPLES))) {
  sid <- SAMPLES$sample_id[i]
  gsm <- SAMPLES$gsm[i]
  ln  <- SAMPLES$ln_status[i]
  um_px <- get_um_per_px(gsm, sid)
  slice_um_px[[sid]] <- um_px

  df <- spots[spots$sample_id == sid, , drop = FALSE]
  tam_df <- df[df$is_SPP1TAM_spot == TRUE, , drop = FALSE]
  mal_df <- df[df$is_TM4SF1Malig_spot == TRUE, , drop = FALSE]

  ## (1) SPP1TAM -> nearest other SPP1TAM (phenoptr natively excludes self)
  csd_tam <- data.frame(
    `Cell ID` = seq_len(nrow(tam_df)),
    `Cell X Position` = as.numeric(tam_df$imagecol),
    `Cell Y Position` = as.numeric(tam_df$imagerow),
    Phenotype = rep("SPP1TAM", nrow(tam_df)),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  nn_tam <- phenoptr::find_nearest_distance(csd_tam, phenotypes = "SPP1TAM")
  d_tam2tam_px <- as.numeric(nn_tam[["Distance to SPP1TAM"]])
  tam_self_excl_map <- setNames(d_tam2tam_px, tam_df$spot_id)

  phenoptr_rows[[length(phenoptr_rows) + 1L]] <- data.frame(
    distance_mode = "cross_spot_exclude_self",
    query_type = "SPP1TAM_to_SPP1TAM",
    spot_id = tam_df$spot_id,
    sample_id = sid,
    ln_status = ln,
    phenoptr_dist_px = d_tam2tam_px,
    phenoptr_dist_um = d_tam2tam_px * um_px,
    stringsAsFactors = FALSE
  )

  ## (2) TM4SF1Malig -> nearest OTHER SPP1TAM (phenoptr::find_nearest_distance
  ## natively computes min distance > 0, i.e., strictly cross_spot_exclude_self!)
  csd_both <- data.frame(
    `Cell ID` = seq_len(nrow(mal_df) + nrow(tam_df)),
    `Cell X Position` = c(as.numeric(mal_df$imagecol), as.numeric(tam_df$imagecol)),
    `Cell Y Position` = c(as.numeric(mal_df$imagerow), as.numeric(tam_df$imagerow)),
    Phenotype = c(rep("TM4SF1Malig", nrow(mal_df)), rep("SPP1TAM", nrow(tam_df))),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  nn_both <- phenoptr::find_nearest_distance(csd_both, phenotypes = c("TM4SF1Malig", "SPP1TAM"))
  d_mal2tam_cross_px <- as.numeric(nn_both[["Distance to SPP1TAM"]][seq_len(nrow(mal_df))])
  stopifnot(all(is.finite(d_mal2tam_cross_px)), all(d_mal2tam_cross_px > 0))

  phenoptr_rows[[length(phenoptr_rows) + 1L]] <- data.frame(
    distance_mode = "cross_spot_exclude_self",
    query_type = "TM4SF1Malig_to_SPP1TAM",
    spot_id = mal_df$spot_id,
    sample_id = sid,
    ln_status = ln,
    phenoptr_dist_px = d_mal2tam_cross_px,
    phenoptr_dist_um = d_mal2tam_cross_px * um_px,
    stringsAsFactors = FALSE
  )

  ## (3) TM4SF1Malig -> nearest SPP1TAM including same-spot co-enrichment (d == 0 if co-enriched)
  is_co <- mal_df$spot_id %in% tam_df$spot_id
  d_mal2tam_incl_px <- ifelse(is_co, 0, d_mal2tam_cross_px)

  phenoptr_rows[[length(phenoptr_rows) + 1L]] <- data.frame(
    distance_mode = "including_same_spot",
    query_type = "TM4SF1Malig_to_SPP1TAM",
    spot_id = mal_df$spot_id,
    sample_id = sid,
    ln_status = ln,
    phenoptr_dist_px = d_mal2tam_incl_px,
    phenoptr_dist_um = d_mal2tam_incl_px * um_px,
    stringsAsFactors = FALSE
  )
  msg("%s (%s): TAM=%d, Malig=%d, coenriched=%d | phenoptr done",
      sid, ln, nrow(tam_df), nrow(mal_df), sum(is_co))
}

ph_df <- do.call(rbind, phenoptr_rows)
merged <- merge(
  fnn_nn, ph_df,
  by = c("distance_mode", "query_type", "spot_id", "sample_id", "ln_status"),
  all = TRUE
)
stopifnot(
  nrow(merged) == nrow(fnn_nn),
  nrow(merged) == nrow(ph_df),
  !any(is.na(merged$phenoptr_dist_um)),
  !any(is.na(merged$dist_um))
)
merged$abs_diff_px <- abs(merged$phenoptr_dist_px - merged$dist_px)
merged$abs_diff_um <- abs(merged$phenoptr_dist_um - merged$dist_um)

max_diff_px <- max(merged$abs_diff_px)
max_diff_um <- max(merged$abs_diff_um)
msg("Global FNN vs native phenoptr reconciliation (%d rows): max_abs_diff_px=%.3e, max_abs_diff_um=%.3e",
    nrow(merged), max_diff_px, max_diff_um)
stopifnot(max_diff_um < 1e-9)

## Per-slice x mode x query_type summary table
dt <- data.table::as.data.table(merged)
summary_dt <- dt[, .(
  n_pairs = .N,
  n_same_spot_zero = sum(phenoptr_dist_um == 0),
  phenoptr_median_um = median(phenoptr_dist_um),
  fnn_median_um = median(dist_um),
  max_abs_diff_px = max(abs_diff_px),
  max_abs_diff_um = max(abs_diff_um),
  exact_match_1e9 = all(abs_diff_um < 1e-9)
), by = .(sample_id, ln_status, distance_mode, query_type)]

pooled_dt <- dt[, .(
  sample_id = "ALL_4_SLICES",
  ln_status = "ALL",
  n_pairs = .N,
  n_same_spot_zero = sum(phenoptr_dist_um == 0),
  phenoptr_median_um = median(phenoptr_dist_um),
  fnn_median_um = median(dist_um),
  max_abs_diff_px = max(abs_diff_px),
  max_abs_diff_um = max(abs_diff_um),
  exact_match_1e9 = all(abs_diff_um < 1e-9)
), by = .(distance_mode, query_type)]
setcolorder(pooled_dt, names(summary_dt))
recon_out <- rbind(summary_dt, pooled_dt)

out_tsv <- file.path(FIG04, "fig04_phenoptr_nn_reconciliation.tsv")
data.table::fwrite(recon_out, out_tsv, sep = "\t", quote = FALSE)
msg("wrote %s (%d rows)", basename(out_tsv), nrow(recon_out))

receipt <- list(
  step = "07b_phenoptr_native",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = 42L,
  engine = paste0("phenoptr ", as.character(packageVersion("phenoptr")), "::find_nearest_distance"),
  total_pairs_reconciled = nrow(merged),
  global_max_abs_diff_px = max_diff_px,
  global_max_abs_diff_um = max_diff_um,
  exact_agreement_with_fnn = (max_diff_um < 1e-9),
  modes_preserved = c("cross_spot_exclude_self", "including_same_spot"),
  um_per_px = slice_um_px,
  outputs = c("data_small/fig04/fig04_phenoptr_nn_reconciliation.tsv")
)
jsonlite::write_json(receipt, file.path(RUNS, "step07b_phenoptr_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
msg("done -> runs/step07b_phenoptr_receipt.json")
