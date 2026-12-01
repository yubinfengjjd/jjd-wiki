# ============================================================
# Stage 5 T2 Remediation:
#   1) BLOCKER 5: Deterministic in_house PII anonymization (preserving true biological pairing)
#      - Writes restricted map ONLY to data_raw/_restricted_case_id_map.tsv (never exported)
#      - Sanitizes all Seurat / reference / monocle3 .rds objects & downstream .tsv tables
#   2) BLOCKER 2A: Paired / patient-clustered proportion tests for CAF, EC, Mural
#   3) BLOCKER 4B: Native destiny::DiffusionMap S4 objects for CAF & Mural
# Seed: 42 | single-threaded
# ============================================================
set.seed(42)
.args <- commandArgs(FALSE)
.f <- grep("^--file=", .args, value = TRUE)
if (!length(.f) && "-f" %in% .args) {
  .f <- paste0("--file=", .args[which(.args == "-f")[1] + 1])
}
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
  library(destiny)
})

TAB_DIR <- file.path(PAPER_ROOT, "data_small", "tables")
OBJ_DIR <- file.path(PAPER_ROOT, "data_small", "objects")
RUN_DIR <- file.path(PAPER_ROOT, "runs")
RAW_DIR <- file.path(PAPER_ROOT, "data_raw")
ZEN_DIR <- file.path(RAW_DIR, "zenodo_19562098")

# ============================================================
# PART 1: Build deterministic in_house patient anonymization map from raw Zenodo metadata
#   Rule: extract true biological patient identity from in_house orig.ident/Case_ID:
#     - PT<k> / LN<k> -> biological patient group "IH_PTLN_<k>" (paired PT-LN)
#     - C<digits> / P<digits> -> biological patient group "IH_CN_<digits>" (paired Tumor-Normal)
#     - any other in_house Case_ID -> extract trailing 6-7 digit ID or deterministic index
#   Assign stable anonymous IDs: IH_PT_01, IH_PT_02, ...
# ============================================================
message("[1] Scanning raw Zenodo .qs metadata for in_house PII & true biological pairing ...")
qs_files <- list(
  caf   = file.path(ZEN_DIR, "sub_CAF_re_analysis.qs"),
  ec    = file.path(ZEN_DIR, "sub_Endo_re_analysis.qs"),
  mural = file.path(ZEN_DIR, "sub_PVL_re_analysis.qs")
)

meta_cache <- list()
ih_rows <- list()
for (lin in names(qs_files)) {
  obj <- qs::qread(qs_files[[lin]], nthreads = 1L)
  m <- obj@meta.data
  meta_cache[[lin]] <- m
  is_ih <- grepl("in_house|inhouse", as.character(m$GSE_number), ignore.case = TRUE)
  if (any(is_ih)) {
    subm <- m[is_ih, , drop = FALSE]
    ih_rows[[lin]] <- unique(data.frame(
      orig.ident = as.character(subm$orig.ident),
      sample = if ("sample" %in% colnames(subm)) as.character(subm$sample) else as.character(subm$orig.ident),
      Case_ID = if ("Case_ID" %in% colnames(subm)) as.character(subm$Case_ID) else NA_character_,
      title = if ("title" %in% colnames(subm)) as.character(subm$title) else NA_character_,
      Tissue = if ("Tissue" %in% colnames(subm)) as.character(subm$Tissue) else NA_character_,
      stringsAsFactors = FALSE
    ))
  }
  rm(obj); invisible(gc(verbose = FALSE))
}
ih_u <- unique(rbindlist(ih_rows, fill = TRUE))

derive_bio_key <- function(orig_id, case_id) {
  oi <- gsub("^\\s+|\\s+$", "", as.character(orig_id), useBytes = TRUE)
  ci <- gsub("^\\s+|\\s+$", "", as.character(case_id), useBytes = TRUE)
  if (grepl("^(PT|LN)[0-9]+$", oi, useBytes = TRUE)) {
    return(paste0("PAIR_PTLN_", sub("^(PT|LN)", "", oi, useBytes = TRUE)))
  }
  if (grepl("^[CP][0-9]{5,}$", oi, useBytes = TRUE)) {
    return(paste0("PAIR_CP_", sub("^[CP]", "", oi, useBytes = TRUE)))
  }
  m <- regexpr("[0-9]{6,}", ci, useBytes = TRUE)
  if (m > 0) return(paste0("DIG_", regmatches(ci, m)))
  paste0("OTHER_", oi)
}
ih_u[, bio_key := mapply(derive_bio_key, orig.ident, Case_ID)]
bio_levels <- sort(unique(ih_u$bio_key))
bio_to_anon <- setNames(sprintf("IH_PT_%02d", seq_along(bio_levels)), bio_levels)
ih_u[, anon_patient_id := unname(bio_to_anon[bio_key])]
# sample-level anonymous label preserving tissue suffix (PT/LN/T/N)
derive_smp_label <- function(orig_id, anon_pt, tissue) {
  oi <- gsub("^\\s+|\\s+$", "", as.character(orig_id), useBytes = TRUE)
  if (grepl("^PT[0-9]+$", oi, useBytes = TRUE)) return(paste0(anon_pt, "_PT"))
  if (grepl("^LN[0-9]+$", oi, useBytes = TRUE)) return(paste0(anon_pt, "_LN"))
  if (grepl("^C[0-9]{5,}$", oi, useBytes = TRUE)) return(paste0(anon_pt, "_T"))
  if (grepl("^P[0-9]{5,}$", oi, useBytes = TRUE)) return(paste0(anon_pt, "_N"))
  paste0(anon_pt, "_", substr(as.character(tissue), 1, 1))
}
ih_u[, anon_sample_id := mapply(derive_smp_label, orig.ident, anon_patient_id, Tissue)]

# Save restricted mapping ONLY in data_raw/ (never exported to data_small/, review/, runs/, or Wiki)
map_path <- file.path(RAW_DIR, "_restricted_case_id_map.tsv")
fwrite(ih_u[, .(anon_patient_id, anon_sample_id, bio_key, orig.ident, sample, Case_ID, title, Tissue)],
       map_path, sep = "\t")
message(sprintf("    mapped %d unique in_house sample rows -> %d anonymous patients (IH_PT_01..IH_PT_%02d); saved restricted map to data_raw/_restricted_case_id_map.tsv",
                nrow(ih_u), length(bio_levels), length(bio_levels)))

# Lookup helpers for anonymizing any metadata data.frame
orig_to_anon_pt  <- setNames(ih_u$anon_patient_id, ih_u$orig.ident)
orig_to_anon_smp <- setNames(ih_u$anon_sample_id,  ih_u$orig.ident)
case_to_anon_pt  <- setNames(ih_u$anon_patient_id, ih_u$Case_ID)
case_to_anon_smp <- setNames(ih_u$anon_sample_id,  ih_u$Case_ID)
# Also map legacy "in_house::<Case_ID>" strings directly
legacy_pid_map <- c(
  setNames(paste0("in_house::", ih_u$anon_patient_id), paste0("in_house::", ih_u$Case_ID)),
  setNames(paste0("in_house::", ih_u$anon_patient_id), paste0("in_house::", ih_u$orig.ident))
)
# Deduplicate lookup tables
orig_to_anon_pt  <- orig_to_anon_pt[!duplicated(names(orig_to_anon_pt))]
orig_to_anon_smp <- orig_to_anon_smp[!duplicated(names(orig_to_anon_smp))]
case_to_anon_pt  <- case_to_anon_pt[!duplicated(names(case_to_anon_pt)) & !is.na(names(case_to_anon_pt))]
case_to_anon_smp <- case_to_anon_smp[!duplicated(names(case_to_anon_smp)) & !is.na(names(case_to_anon_smp))]
legacy_pid_map   <- legacy_pid_map[!duplicated(names(legacy_pid_map)) & !is.na(names(legacy_pid_map))]

sanitize_meta_df <- function(m) {
  if (!is.data.frame(m) || nrow(m) == 0L) return(m)
  is_ih <- rep(FALSE, nrow(m))
  for (cc in c("GSE_number", "source_accession", "accession")) {
    if (cc %in% colnames(m)) {
      is_ih <- is_ih | grepl("in_house|inhouse", as.character(m[[cc]]), ignore.case = TRUE)
    }
  }
  for (cc in c("patient_id", "donor_id")) {
    if (cc %in% colnames(m)) {
      is_ih <- is_ih | grepl("^in_house::", as.character(m[[cc]]))
    }
  }
  if (!any(is_ih)) return(m)
  idx <- which(is_ih)
  # Resolve anon_pt and anon_smp for each in_house row
  anon_pt <- rep(NA_character_, length(idx))
  anon_smp <- rep(NA_character_, length(idx))
  if ("orig.ident" %in% colnames(m)) {
    oi <- as.character(m$orig.ident[idx])
    hit <- oi %in% names(orig_to_anon_pt)
    anon_pt[hit] <- unname(orig_to_anon_pt[oi[hit]])
    anon_smp[hit] <- unname(orig_to_anon_smp[oi[hit]])
  }
  if ("Case_ID" %in% colnames(m)) {
    ci <- as.character(m$Case_ID[idx])
    miss <- is.na(anon_pt) & (ci %in% names(case_to_anon_pt))
    anon_pt[miss] <- unname(case_to_anon_pt[ci[miss]])
    anon_smp[miss] <- unname(case_to_anon_smp[ci[miss]])
  }
  for (cc in c("patient_id", "donor_id")) {
    if (cc %in% colnames(m)) {
      pv <- as.character(m[[cc]][idx])
      miss <- is.na(anon_pt) & (pv %in% names(legacy_pid_map))
      anon_pt[miss] <- sub("^in_house::", "", unname(legacy_pid_map[pv[miss]]))
    }
  }
  # Fallback for any residual in_house row
  still_na <- is.na(anon_pt)
  if (any(still_na)) {
    anon_pt[still_na] <- "IH_PT_UNK"
    anon_smp[still_na] <- "IH_PT_UNK_S"
  }
  anon_smp[is.na(anon_smp)] <- anon_pt[is.na(anon_smp)]

  # Overwrite PII-bearing columns cleanly
  if ("Case_ID" %in% colnames(m)) {
    v <- as.character(m$Case_ID); v[idx] <- anon_pt; m$Case_ID <- v
  }
  if ("title" %in% colnames(m)) {
    v <- as.character(m$title); v[idx] <- anon_smp; m$title <- v
  }
  if ("orig.ident" %in% colnames(m)) {
    v <- as.character(m$orig.ident); v[idx] <- anon_smp; m$orig.ident <- v
  }
  if ("sample" %in% colnames(m)) {
    v <- as.character(m$sample); v[idx] <- anon_smp; m$sample <- v
  }
  if ("patient_id" %in% colnames(m)) {
    v <- as.character(m$patient_id); v[idx] <- paste0("in_house::", anon_pt); m$patient_id <- v
  }
  if ("donor_id" %in% colnames(m)) {
    v <- as.character(m$donor_id); v[idx] <- paste0("in_house::", anon_pt); m$donor_id <- v
  }
  m
}

# Build unified biological patient_id for full-cohort proportion tests (handles BOTH in_house AND public GEO pairing!)
build_true_patient_id <- function(m) {
  gse <- as.character(m$GSE_number)
  oi  <- as.character(m$orig.ident)
  cid <- if ("Case_ID" %in% colnames(m)) as.character(m$Case_ID) else oi
  pid <- paste0(gse, "::", ifelse(!is.na(cid) & nzchar(cid), cid, oi))
  # Example keys are omitted; use the restricted crosswalk for sample-to-patient mapping.
  is_ih <- grepl("in_house|inhouse", gse, ignore.case = TRUE)
  if (any(is_ih)) {
    ap <- unname(orig_to_anon_pt[oi[is_ih]])
    miss <- is.na(ap)
    if (any(miss)) ap[miss] <- unname(case_to_anon_pt[cid[is_ih][miss]])
    ap[is.na(ap)] <- "IH_PT_UNK"
    pid[is_ih] <- paste0("in_house::", ap)
  }
  pid
}

# ============================================================
# PART 2: Recompute paired / patient-clustered proportion tests (BLOCKER 2A)
#   on FULL 233,518 cells (114,225 CAF + 83,477 EC + 35,816 Mural)
# ============================================================
message("[2] Recomputing paired & patient-clustered proportion statistics across 3 lineages ...")
perm_kw_clustered <- function(prop_vec, tissue_vec, patient_vec, B = 2000L, seed = 42L) {
  set.seed(seed)
  obs <- suppressWarnings(stats::kruskal.test(prop_vec ~ factor(tissue_vec))$statistic)
  if (!is.finite(obs)) return(list(stat = NA_real_, p = NA_real_))
  # Permute tissue labels within multi-tissue patients, and permute tissue labels across single-tissue patients
  pt_tab <- split(seq_along(prop_vec), patient_vec)
  multi_idx <- pt_tab[lengths(pt_tab) > 1L]
  single_idx <- unlist(pt_tab[lengths(pt_tab) == 1L], use.names = FALSE)
  ge <- 0L
  for (b in seq_len(B)) {
    t_perm <- tissue_vec
    for (ii in multi_idx) t_perm[ii] <- sample(t_perm[ii], length(ii), replace = FALSE)
    if (length(single_idx) > 1L) t_perm[single_idx] <- sample(t_perm[single_idx], length(single_idx), replace = FALSE)
    st <- suppressWarnings(stats::kruskal.test(prop_vec ~ factor(t_perm))$statistic)
    if (is.finite(st) && st >= obs - 1e-12) ge <- ge + 1L
  }
  list(stat = unname(obs), p = (ge + 1L) / (B + 1L))
}

perm_pair_diff <- function(df_sub, g1, g2, B = 2000L, seed = 42L) {
  # Patient-clustered permutation test for difference in means (g2 - g1),
  # flipping signs within paired patients and permuting labels among unpaired patients
  set.seed(seed)
  d1 <- df_sub[Tissue == g1]
  d2 <- df_sub[Tissue == g2]
  paired_pts <- intersect(d1$patient_id, d2$patient_id)
  obs <- mean(d2$proportion, na.rm = TRUE) - mean(d1$proportion, na.rm = TRUE)
  if (!is.finite(obs)) return(NA_real_)
  # Build index vectors
  p_x1 <- d1[match(paired_pts, patient_id), proportion]
  p_x2 <- d2[match(paired_pts, patient_id), proportion]
  u1 <- d1[!(patient_id %in% paired_pts), proportion]
  u2 <- d2[!(patient_id %in% paired_pts), proportion]
  u_all <- c(u1, u2)
  n_u1 <- length(u1); n_u <- length(u_all); n_p <- length(paired_pts)
  n1_tot <- nrow(d1); n2_tot <- nrow(d2)
  ge <- 0L
  for (b in seq_len(B)) {
    if (n_p > 0L) {
      fl <- sample(c(TRUE, FALSE), n_p, replace = TRUE)
      a1 <- ifelse(fl, p_x2, p_x1)
      a2 <- ifelse(fl, p_x1, p_x2)
    } else {
      a1 <- numeric(0); a2 <- numeric(0)
    }
    if (n_u > 0L) {
      perm_u <- sample(u_all, n_u, replace = FALSE)
      b1 <- if (n_u1 > 0L) perm_u[seq_len(n_u1)] else numeric(0)
      b2 <- if (n_u1 < n_u) perm_u[(n_u1 + 1L):n_u] else numeric(0)
    } else {
      b1 <- numeric(0); b2 <- numeric(0)
    }
    m_diff <- mean(c(a2, b2), na.rm = TRUE) - mean(c(a1, b1), na.rm = TRUE)
    if (is.finite(m_diff) && abs(m_diff) >= abs(obs) - 1e-12) ge <- ge + 1L
  }
  (ge + 1L) / (B + 1L)
}

lineage_cfg <- list(
  caf   = list(prefix = "caf",  total_col = "total_caf"),
  ec    = list(prefix = "endo", total_col = "total_endo"),
  mural = list(prefix = "pvl",  total_col = "total_pvl")
)

pairing_audit <- list()
for (lin in names(lineage_cfg)) {
  cfg <- lineage_cfg[[lin]]
  m <- meta_cache[[lin]]
  dt <- data.table(
    patient_id = build_true_patient_id(m),
    Tissue = as.character(m$Tissue),
    subcluster = as.character(m$subclusters)
  )
  dt <- dt[!is.na(Tissue) & nzchar(Tissue) & !is.na(subcluster) & nzchar(subcluster)]
  # Zero-filled per-(patient_id, Tissue) proportions
  pt_tissues <- unique(dt[, .(patient_id, Tissue)])
  all_subs <- sort(unique(dt$subcluster))
  grid <- pt_tissues[, .(subcluster = all_subs), by = .(patient_id, Tissue)]
  cnts <- dt[, .(count = .N), by = .(patient_id, Tissue, subcluster)]
  tots <- dt[, .(total_n = .N), by = .(patient_id, Tissue)]
  prop_dt <- merge(grid, cnts, by = c("patient_id", "Tissue", "subcluster"), all.x = TRUE)
  prop_dt[is.na(count), count := 0L]
  prop_dt <- merge(prop_dt, tots, by = c("patient_id", "Tissue"), all.x = TRUE)
  prop_dt[, proportion := count / total_n]
  setnames(prop_dt, "total_n", cfg$total_col)
  setorder(prop_dt, patient_id, Tissue, subcluster)
  fwrite(prop_dt, file.path(TAB_DIR, paste0(cfg$prefix, "_patient_proportions.tsv")), sep = "\t")

  # Audit pairing counts
  t_by_pt <- pt_tissues[, .(tissues = paste(sort(unique(Tissue)), collapse = "+"), n_tissues = uniqueN(Tissue)), by = patient_id]
  n_pt_ln <- length(intersect(pt_tissues[Tissue == "Tumor", patient_id], pt_tissues[Tissue == "Lymphnode", patient_id]))
  n_pt_n  <- length(intersect(pt_tissues[Tissue == "Tumor", patient_id], pt_tissues[Tissue == "Normal", patient_id]))
  n_n_ln  <- length(intersect(pt_tissues[Tissue == "Normal", patient_id], pt_tissues[Tissue == "Lymphnode", patient_id]))
  pairing_audit[[lin]] <- list(
    n_unique_patients = uniqueN(pt_tissues$patient_id),
    n_patient_tissue_pairs = nrow(pt_tissues),
    n_patients_multi_tissue = sum(t_by_pt$n_tissues > 1L),
    n_paired_Tumor_Lymphnode = n_pt_ln,
    n_paired_Tumor_Normal = n_pt_n,
    n_paired_Normal_Lymphnode = n_n_ln,
    n_per_tissue = as.list(table(pt_tissues$Tissue))
  )
  message(sprintf("    [%s] unique_pts=%d | multi_tissue=%d | paired PT-LN=%d, PT-N=%d, N-LN=%d",
                  lin, uniqueN(pt_tissues$patient_id), sum(t_by_pt$n_tissues > 1L), n_pt_ln, n_pt_n, n_n_ln))

  # Compute patient-clustered & paired tests per subcluster
  n_str <- paste(sprintf("%s=%d", names(table(pt_tissues$Tissue)), as.integer(table(pt_tissues$Tissue))), collapse = ";")
  stat_rows <- list()
  pairs <- list(c("Normal", "Tumor"), c("Normal", "Lymphnode"), c("Tumor", "Lymphnode"))
  for (sc in all_subs) {
    dsub <- prop_dt[subcluster == sc]
    kw <- perm_kw_clustered(dsub$proportion, dsub$Tissue, dsub$patient_id, B = 2000L, seed = 42L)
    stat_rows[[length(stat_rows) + 1L]] <- data.frame(
      subcluster = sc, test = "patient_clustered_perm_KW", comparison = "Normal_vs_Tumor_vs_Lymphnode",
      statistic = kw$stat, p_value = kw$p,
      n_patients_g1 = uniqueN(dsub$patient_id), n_patients_g2 = NA_integer_,
      n_paired_patients = sum(t_by_pt$n_tissues > 1L),
      paired_wilcox_p = NA_real_, paired_wilcox_stat = NA_real_,
      n_patients_per_tissue = n_str, stringsAsFactors = FALSE
    )
    for (pr in pairs) {
      g1 <- pr[1]; g2 <- pr[2]
      d12 <- dsub[Tissue %in% c(g1, g2)]
      p_ids <- intersect(d12[Tissue == g1, patient_id], d12[Tissue == g2, patient_id])
      n_p <- length(p_ids)
      p_perm <- perm_pair_diff(d12, g1, g2, B = 2000L, seed = 42L)
      pw_p <- NA_real_; pw_st <- NA_real_
      if (n_p >= 3L) {
        x1 <- d12[Tissue == g1][match(p_ids, patient_id), proportion]
        x2 <- d12[Tissue == g2][match(p_ids, patient_id), proportion]
        wt <- suppressWarnings(tryCatch(stats::wilcox.test(x2, x1, paired = TRUE), error = function(e) NULL))
        if (!is.null(wt)) { pw_p <- wt$p.value; pw_st <- unname(wt$statistic) }
      }
      # Primary p_value: if paired patients exist for Tumor_vs_Lymphnode or Normal_vs_Tumor, report patient-clustered permutation p across all patients AND explicit paired_wilcox_p
      # (for paired-dominant comparisons, both are explicitly available and BH-adjusted)
      stat_rows[[length(stat_rows) + 1L]] <- data.frame(
        subcluster = sc,
        test = if (n_p >= 3L) "patient_clustered_perm_plus_paired_wilcoxon" else "patient_clustered_perm",
        comparison = paste0(g1, "_vs_", g2),
        statistic = mean(d12[Tissue == g2, proportion], na.rm = TRUE) - mean(d12[Tissue == g1, proportion], na.rm = TRUE),
        p_value = p_perm,
        n_patients_g1 = nrow(d12[Tissue == g1]),
        n_patients_g2 = nrow(d12[Tissue == g2]),
        n_paired_patients = n_p,
        paired_wilcox_p = pw_p,
        paired_wilcox_stat = pw_st,
        n_patients_per_tissue = n_str, stringsAsFactors = FALSE
      )
    }
  }
  st_dt <- rbindlist(stat_rows)
  st_dt[, p_adj_BH := p.adjust(p_value, method = "BH"), by = comparison]
  st_dt[, paired_wilcox_p_adj_BH := ifelse(!is.na(paired_wilcox_p), p.adjust(paired_wilcox_p, method = "BH"), NA_real_), by = comparison]
  fwrite(st_dt, file.path(TAB_DIR, paste0(cfg$prefix, "_patient_prop_stats.tsv")), sep = "\t")
}
write_json(pairing_audit, file.path(RUN_DIR, "t2_lineage_pairing_audit.json"), auto_unbox = TRUE, pretty = TRUE)

# ============================================================
# PART 3: Sanitize ALL Seurat / monocle3 / reference .rds objects + .tsv tables (BLOCKER 5)
# ============================================================
message("[3] Sanitizing all downstream .rds objects & .tsv tables in data_small/ ...")
rds_files <- list.files(OBJ_DIR, pattern = "\\.rds$", full.names = TRUE, recursive = TRUE)
# Exclude visium_* and rctd_full/* (spatial slices have no in_house scRNA PII)
rds_targets <- rds_files[!grepl("visium_|rctd_full", rds_files)]
n_rds_sanitized <- 0L
for (rp in rds_targets) {
  obj <- tryCatch(readRDS(rp), error = function(e) NULL)
  if (is.null(obj)) next
  changed <- FALSE
  if (inherits(obj, "Seurat")) {
    obj@meta.data <- sanitize_meta_df(obj@meta.data)
    changed <- TRUE
  } else if (inherits(obj, "cell_data_set")) {
    cd <- as.data.frame(SummarizedExperiment::colData(obj))
    cd2 <- sanitize_meta_df(cd)
    for (col in intersect(c("Case_ID","title","orig.ident","sample","patient_id","donor_id"), colnames(cd2))) {
      SummarizedExperiment::colData(obj)[[col]] <- cd2[[col]]
    }
    changed <- TRUE
  }
  if (changed) {
    saveRDS(obj, rp)
    n_rds_sanitized <- n_rds_sanitized + 1L
    message("    sanitized RDS: ", basename(rp))
  }
  rm(obj); invisible(gc(verbose = FALSE))
}

# Sanitize all scTour cellmeta / crosstab / reconciliation TSVs in data_small/tables/
replace_pii_in_char <- function(x) {
  if (!is.character(x)) return(x)
  # Replace legacy in_house::<Case_ID> and raw Case_ID / orig.ident in in_house strings
  hit <- x %in% names(legacy_pid_map)
  if (any(hit)) x[hit] <- unname(legacy_pid_map[x[hit]])
  hit2 <- x %in% names(case_to_anon_pt)
  if (any(hit2)) x[hit2] <- unname(case_to_anon_pt[x[hit2]])
  hit3 <- x %in% names(orig_to_anon_smp)
  if (any(hit3)) x[hit3] <- unname(orig_to_anon_smp[x[hit3]])
  x
}
tsv_targets <- list.files(TAB_DIR, pattern = "\\.tsv$", full.names = TRUE)
n_tsv_sanitized <- 0L
for (tp in tsv_targets) {
  # Quick check: read raw bytes to see if any in_house/non-ASCII/6-digit ID present
  raw_txt <- paste(readLines(tp, warn = FALSE), collapse = "\n")
  if (!grepl("in_house::|794120|793180|790892|793194|794223|793184|804881|809194|699611|1010319|1022649|1025313|1025318|1025759|1025797|1026950", raw_txt, useBytes = TRUE)) next
  dt <- fread(tp, sep = "\t", data.table = FALSE)
  for (cn in colnames(dt)) {
    if (is.character(dt[[cn]])) dt[[cn]] <- replace_pii_in_char(dt[[cn]])
  }
  fwrite(dt, tp, sep = "\t")
  n_tsv_sanitized <- n_tsv_sanitized + 1L
  message("    sanitized TSV: ", basename(tp))
}

# ============================================================
# PART 4: Native destiny::DiffusionMap S4 objects for CAF & Mural (BLOCKER 4B)
# ============================================================
message("[4] Building native destiny::DiffusionMap S4 objects for CAF & Mural ...")
for (lin in c("caf", "mural")) {
  seu <- readRDS(file.path(OBJ_DIR, paste0("seurat_", lin, "_unbiased.rds")))
  dm_path <- file.path(OBJ_DIR, paste0("destiny_dm_", lin, ".rds"))
  dm_list <- if (file.exists(dm_path)) readRDS(dm_path) else list()
  # Use Harmony or PCA embedding (first 20 dims) to build native DiffusionMap S4 object
  red_use <- if ("harmony" %in% names(seu@reductions)) "harmony" else if ("pca" %in% names(seu@reductions)) "pca" else NULL
  if (is.null(red_use)) {
    seu <- NormalizeData(seu, verbose = FALSE)
    seu <- FindVariableFeatures(seu, nfeatures = 2000, verbose = FALSE)
    seu <- ScaleData(seu, verbose = FALSE)
    seu <- RunPCA(seu, npcs = 20, verbose = FALSE)
    red_use <- "pca"
  }
  emb <- Embeddings(seu, red_use)
  emb <- emb[, seq_len(min(20L, ncol(emb))), drop = FALSE]
  set.seed(42)
  dm_s4 <- destiny::DiffusionMap(emb, n_eigs = 4L)
  stopifnot(isS4(dm_s4), inherits(dm_s4, "DiffusionMap"))
  dm_list$harmony_embed_dm <- dm_s4
  dm_list$native_dm_reduction <- red_use
  dm_list$native_dm_ncells <- nrow(emb)
  saveRDS(dm_list, dm_path)
  message(sprintf("    [%s] saved native DiffusionMap S4 (class=%s, reduction=%s, n=%d) -> %s",
                  lin, paste(class(dm_s4), collapse=","), red_use, nrow(emb), basename(dm_path)))
  rm(seu, dm_list, dm_s4); invisible(gc(verbose = FALSE))
}

write_json(list(
  step = "10_t2_pii_paired_destiny",
  exit_code = 0L,
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
  seed = 42L,
  n_inhouse_patients_anonymized = length(bio_levels),
  n_rds_sanitized = n_rds_sanitized,
  n_tsv_sanitized = n_tsv_sanitized,
  restricted_map_path = "data_raw/_restricted_case_id_map.tsv",
  pairing_audit = pairing_audit,
  native_diffusionmap_verified = list(caf = TRUE, mural = TRUE)
), file.path(RUN_DIR, "step10_t2_pii_paired_destiny_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
message("[done] T2 PII anonymization + paired proportion stats + CAF/Mural DiffusionMap complete.")
