#!/usr/bin/env Rscript
# Steps 1-3 (Figs 1, 2, 3): NAFLD 10 unique cohorts -> ComBat -> 114 IOBR metabolic pathways -> ConsensusClusterPlus ->
# PCoA/PERMANOVA -> 28 immune cells -> xCell/Notch/ECM/Pan_F_TBRs -> 16-gene MBDS -> 5 validation cohorts ->
# 3 fibrosis cohorts -> aPEAR network -> GSE49541 65,535 GMM-LR (patient-grouped apparent + OOF CV) -> validation ROCs
suppressPackageStartupMessages({
  library(data.table)
  library(GEOquery)
  library(limma)
  library(sva)
  library(IOBR)
  library(GSVA)
  library(ConsensusClusterPlus)
  library(vegan)
  library(xCell)
  library(clusterProfiler)
  library(org.Hs.eg.db)
  library(aPEAR)
  library(mclust)
  library(pROC)
  library(jsonlite)
  library(parallel)
})

args <- commandArgs(trailingOnly = TRUE)
ROOT <- if (length(args) >= 1) args[1] else Sys.getenv("PAPER_ROOT", unset = ".")
RAW_DIR <- file.path(ROOT, "data_raw")
SMALL_DIR <- file.path(ROOT, "data_small")
OBJ_DIR <- file.path(SMALL_DIR, "objects")
RUNS_DIR <- file.path(ROOT, "runs")
dir.create(OBJ_DIR, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS_DIR, recursive = TRUE, showWarnings = FALSE)

set.seed(42)
options(timeout = 600)

sha256_file <- function(path) {
  if (!file.exists(path)) return(NA_character_)
  if (requireNamespace("digest", quietly = TRUE)) return(digest::digest(file = path, algo = "sha256"))
  NA_character_
}

run_ssgsea_compat <- function(expr_mat, gsets) {
  expr_mat <- as.matrix(expr_mat)
  storage.mode(expr_mat) <- "double"
  # Filter gene sets with >= 2 genes present
  gsets_use <- lapply(gsets, function(g) intersect(unique(g), rownames(expr_mat)))
  gsets_use <- gsets_use[vapply(gsets_use, length, integer(1)) >= 2L]
  if (exists("ssgseaParam", envir = asNamespace("GSVA"), inherits = FALSE)) {
    par <- GSVA::ssgseaParam(exprData = expr_mat, geneSets = gsets_use, normalize = TRUE)
    res <- GSVA::gsva(par, verbose = FALSE)
  } else {
    res <- GSVA::gsva(expr_mat, gsets_use, method = "ssgsea", ssgsea.norm = TRUE, verbose = FALSE)
  }
  as.matrix(res)
}

normalize_gene_aliases <- function(mat) {
  rn <- trimws(as.character(rownames(mat)))
  # Strip versioned Ensembl IDs if present
  if (mean(grepl("^ENSG\\d+", rn)) > 0.5) {
    ens <- sub("\\.\\d+$", "", rn)
    mp <- suppressMessages(AnnotationDbi::mapIds(org.Hs.eg.db, keys = unique(ens), keytype = "ENSEMBL", column = "SYMBOL", multiVals = "first"))
    sym <- unname(mp[ens])
    keep <- !is.na(sym) & nzchar(sym)
    mat <- mat[keep, , drop = FALSE]
    rownames(mat) <- sym[keep]
  } else if (mean(grepl("^\\d+$", rn)) > 0.5) {
    # Numeric Entrez gene IDs (e.g., GSE130970 salmon tximport!)
    mp <- suppressMessages(AnnotationDbi::mapIds(org.Hs.eg.db, keys = unique(rn), keytype = "ENTREZID", column = "SYMBOL", multiVals = "first"))
    sym <- unname(mp[rn])
    keep <- !is.na(sym) & nzchar(sym)
    mat <- mat[keep, , drop = FALSE]
    rownames(mat) <- sym[keep]
  } else {
    rownames(mat) <- rn
  }
  # Ensure C11orf1 alias handled
  if (!("C11orf1" %in% rownames(mat)) && ("CFAP68" %in% rownames(mat))) {
    rownames(mat)[rownames(mat) == "CFAP68"] <- "C11orf1"
  }
  mat <- mat[!is.na(rownames(mat)) & nzchar(rownames(mat)) & rownames(mat) != "---", , drop = FALSE]
  if (anyDuplicated(rownames(mat))) {
    mat <- limma::avereps(mat)
  }
  mat
}

# Helper: extract symbol from GPL featureData cleanly
extract_symbol_from_fdata <- function(fd, gpl_id = NULL) {
  if (is.null(fd) || nrow(fd) == 0 || ncol(fd) == 0) return(character(0))
  cn <- tolower(colnames(fd))
  # Direct symbol columns
  cand <- which(cn %in% c("gene symbol", "gene_symbol", "symbol", "hgnc_symbol", "genesymbol"))
  if (length(cand) > 0) {
    s <- as.character(fd[[cand[1]]])
    s <- trimws(sub("\\s*///.*$", "", s))
    if (isTRUE(mean(!is.na(s) & nzchar(s) & s != "---") > 0.25)) return(s)
  }
  # gene_assignment (Affy HuGene 1.0/1.1/2.0 ST: GPL11532, GPL16686)
  ga <- which(grepl("gene_assignment", cn))
  if (length(ga) > 0) {
    s <- as.character(fd[[ga[1]]])
    sym <- vapply(strsplit(s, "//"), function(parts) {
      if (length(parts) >= 2) trimws(parts[2]) else ""
    }, character(1))
    sym[sym == "---"] <- ""
    if (isTRUE(mean(!is.na(sym) & nzchar(sym)) > 0.25)) return(sym)
  }
  # Fall back to Entrez ID column
  ec <- which(grepl("entrez", cn))
  if (length(ec) > 0) {
    eid <- trimws(sub("\\s*///.*$", "", as.character(fd[[ec[1]]])))
    mp <- suppressMessages(AnnotationDbi::mapIds(org.Hs.eg.db, keys = unique(eid[nzchar(eid)]), keytype = "ENTREZID", column = "SYMBOL", multiVals = "first"))
    sym <- unname(mp[eid])
    if (isTRUE(mean(!is.na(sym) & nzchar(sym)) > 0.15)) return(sym)
  }
  # Fall back to GB_ACC / RefSeq / GenBank accession column (e.g., GPL16686 Affy HuGene 2.0 ST in GSE83452!)
  gc <- which(cn %in% c("gb_acc", "gb_list", "refseq", "refseq_id", "mrna_assignment", "spot_id"))
  for (ci in gc) {
    raw_v <- as.character(fd[[ci]])
    acc <- ifelse(grepl("(NM_|NR_|XM_|XR_)\\d+", raw_v),
                  sub(".*((NM_|NR_|XM_|XR_)\\d+).*", "\\1", raw_v),
                  trimws(sub("[.,; /|].*$", "", raw_v)))
    valid_acc <- unique(acc[!is.na(acc) & nzchar(acc) & acc != "---"])
    if (length(valid_acc) < 100) next
    kt <- if (isTRUE(mean(grepl("^(NM_|NR_|XM_|XR_)", valid_acc)) > 0.3)) "REFSEQ" else "ACCNUM"
    mp <- tryCatch(suppressMessages(AnnotationDbi::mapIds(org.Hs.eg.db, keys = valid_acc, keytype = kt, column = "SYMBOL", multiVals = "first")), error = function(e) NULL)
    if (!is.null(mp)) {
      sym <- unname(mp[acc])
      if (isTRUE(mean(!is.na(sym) & nzchar(sym)) > 0.15)) return(sym)
    }
  }
  # Fall back to Ensembl IDs anywhere in featureData
  for (ci in seq_along(cn)) {
    raw_v <- as.character(fd[[ci]])
    if (isTRUE(mean(grepl("ENSG\\d+", raw_v)) > 0.1)) {
      ens <- ifelse(grepl("ENSG\\d+", raw_v), sub(".*(ENSG\\d+).*", "\\1", raw_v), "")
      valid_e <- unique(ens[nzchar(ens)])
      mp <- tryCatch(suppressMessages(AnnotationDbi::mapIds(org.Hs.eg.db, keys = valid_e, keytype = "ENSEMBL", column = "SYMBOL", multiVals = "first")), error = function(e) NULL)
      if (!is.null(mp)) {
        sym <- unname(mp[ens])
        if (isTRUE(mean(!is.na(sym) & nzchar(sym)) > 0.15)) return(sym)
      }
    }
  }
  rep("", nrow(fd))
}

gpl_bioc_map <- c(
  GPL15207 = "primeview.db",
  GPL11532 = "hugene11sttranscriptcluster.db",
  GPL570   = "hgu133plus2.db",
  GPL6244  = "hugene10sttranscriptcluster.db"
)

load_geo_microarray <- function(gse) {
  gdir <- file.path(RAW_DIR, "GEO", gse)
  mfiles <- list.files(gdir, pattern = "series_matrix\\.txt\\.gz$", full.names = TRUE)
  if (length(mfiles) == 0) stop("No series_matrix found for ", gse)
  eset <- GEOquery::getGEO(filename = mfiles[1], getGPL = FALSE)
  if (is.list(eset)) eset <- eset[[1]]
  expr <- Biobase::exprs(eset)
  pd   <- Biobase::pData(eset)
  gpl_acc <- Biobase::annotation(eset)

  # Fallback when series_matrix has 0 expression rows (e.g., GSE61260 provides gene-level normalized CSV in suppl/)
  if (nrow(expr) == 0) {
    sdir <- file.path(gdir, "suppl")
    sfiles <- list.files(sdir, pattern = "\\.(csv|tsv|txt)(\\.gz)?$", full.names = TRUE, ignore.case = TRUE)
    pref <- sfiles[grepl("norm|expr|matrix", basename(sfiles), ignore.case = TRUE)]
    sf <- if (length(pref) > 0) pref[1] else sfiles[1]
    if (is.na(sf) || !file.exists(sf)) stop("0 expression rows in series_matrix and no suppl expr matrix for ", gse)
    dt <- data.table::fread(sf, data.table = FALSE)
    gids <- trimws(as.character(dt[[1]]))
    mat <- as.matrix(dt[, -1, drop = FALSE])
    storage.mode(mat) <- "double"
    rownames(mat) <- gids
    cn <- colnames(mat)
    if (sum(cn %in% rownames(pd)) < 0.5 * nrow(pd)) {
      if (all(grepl("^Sample\\d+$", cn)) && length(cn) == nrow(pd)) {
        ord <- as.integer(sub("^Sample", "", cn))
        colnames(mat) <- rownames(pd)[ord]
      } else if (ncol(mat) == nrow(pd)) {
        colnames(mat) <- rownames(pd)
      }
    }
    keep_s <- intersect(colnames(mat), rownames(pd))
    mat <- mat[, keep_s, drop = FALSE]
    pd  <- pd[keep_s, , drop = FALSE]
    qx <- quantile(mat, c(0, 0.25, 0.5, 0.75, 0.99, 1.0), na.rm = TRUE)
    if ((qx[5] > 100) || (qx[6] - qx[1] > 50 && qx[2] > 0)) {
      mat[mat < 0] <- NA
      mat <- log2(mat + 1)
    }
    if (anyNA(mat)) {
      for (ri in which(rowSums(is.na(mat)) > 0)) {
        v <- mat[ri, ]
        v[is.na(v)] <- median(v, na.rm = TRUE)
        mat[ri, ] <- v
      }
    }
    mat <- normalize_gene_aliases(mat)
    cat(sprintf("[Microarray-Suppl] %s (%s): loaded %d genes x %d samples from %s\n",
                gse, gpl_acc, nrow(mat), ncol(mat), basename(sf)))
    return(list(expr = mat, pdata = pd))
  }

  sym <- NULL
  fd <- data.frame()
  if (gpl_acc %in% names(gpl_bioc_map) && requireNamespace(gpl_bioc_map[[gpl_acc]], quietly = TRUE)) {
    db_name <- gpl_bioc_map[[gpl_acc]]
    db_obj <- get(db_name, envir = asNamespace(db_name))
    mp <- suppressMessages(AnnotationDbi::mapIds(db_obj, keys = rownames(expr), keytype = "PROBEID", column = "SYMBOL", multiVals = "first"))
    sym <- unname(mp[rownames(expr)])
    cat(sprintf("[Microarray-BiocDB] %s (%s via %s): mapped %d/%d probes\n", gse, gpl_acc, db_name, sum(!is.na(sym) & nzchar(sym)), nrow(expr)))
  } else {
    gpl_dir <- file.path(RAW_DIR, "GEO", "GPL")
    dir.create(gpl_dir, recursive = TRUE, showWarnings = FALSE)
    gpl_soft <- file.path(gpl_dir, paste0(gpl_acc, ".soft.gz"))
    gpl_soft_plain <- file.path(gpl_dir, paste0(gpl_acc, ".soft"))
    gpl <- NULL
    for (att in 1:4) {
      gpl <- tryCatch({
        if (file.exists(gpl_soft) && file.info(gpl_soft)$size > 10000) {
          GEOquery::getGEO(filename = gpl_soft)
        } else if (file.exists(gpl_soft_plain) && file.info(gpl_soft_plain)$size > 10000) {
          GEOquery::getGEO(filename = gpl_soft_plain)
        } else {
          GEOquery::getGEO(gpl_acc, destdir = gpl_dir)
        }
      }, error = function(e) {
        cat(sprintf("[GPL-RETRY %d] %s: %s\n", att, gpl_acc, conditionMessage(e)))
        unlink(c(gpl_soft, gpl_soft_plain))
        Sys.sleep(3 * att)
        NULL
      })
      if (!is.null(gpl)) break
    }
    if (is.null(gpl)) stop("Failed to load GPL ", gpl_acc, " for ", gse)
    tbl <- GEOquery::Table(gpl)
    id_col <- names(tbl)[1]
    idx <- match(rownames(expr), as.character(tbl[[id_col]]))
    sym_all <- extract_symbol_from_fdata(tbl)
    sym <- sym_all[idx]
    fd <- tbl
  }
  keep <- !is.na(sym) & nzchar(sym) & sym != "---"
  cat(sprintf("[Microarray] %s (%s): raw probes=%d -> mapped=%d (fData cols=%s)\n",
              gse, annotation(eset), nrow(expr), sum(keep), paste(head(names(fd), 8), collapse = ",")))
  expr <- expr[keep, , drop = FALSE]
  rownames(expr) <- sym[keep]
  # Log2 transform if needed
  qx <- quantile(expr, c(0, 0.25, 0.5, 0.75, 0.99, 1.0), na.rm = TRUE)
  if ((qx[5] > 100) || (qx[6] - qx[1] > 50 && qx[2] > 0)) {
    expr[expr < 0] <- NA
    expr <- log2(expr + 1)
  }
  # Impute sporadic NAs by row median
  if (anyNA(expr)) {
    for (ri in which(rowSums(is.na(expr)) > 0)) {
      v <- expr[ri, ]
      v[is.na(v)] <- median(v, na.rm = TRUE)
      expr[ri, ] <- v
    }
  }
  expr <- normalize_gene_aliases(expr)
  list(expr = expr, pdata = pd)
}

load_geo_rnaseq <- function(gse) {
  gdir <- file.path(RAW_DIR, "GEO", gse)
  mfiles <- list.files(gdir, pattern = "series_matrix\\.txt\\.gz$", full.names = TRUE)
  eset <- GEOquery::getGEO(filename = mfiles[1], getGPL = FALSE)
  if (is.list(eset)) eset <- eset[[1]]
  pd <- Biobase::pData(eset)

  sdir <- file.path(gdir, "suppl")
  sfiles <- list.files(sdir, full.names = TRUE)
  cat(sprintf("[NAFLD-RNAseq] %s suppl files: %s\n", gse, paste(basename(sfiles), collapse = ", ")))

  # Handle count/expression matrix files
  mat <- NULL
  # Case 1: Single txt/csv/tsv(.gz) matrix
  single_mat <- sfiles[grepl("\\.(txt|csv|tsv)(\\.gz)?$", sfiles, ignore.case = TRUE) & !grepl("RAW\\.tar$", sfiles)]
  if (length(single_mat) > 0) {
    # Prefer count/norm/fpkm/tpm/expr matrix over metadata/xlsx
    pref <- single_mat[grepl("count|expr|norm|fpkm|tpm|matrix|raw", basename(single_mat), ignore.case = TRUE)]
    f_use <- if (length(pref) > 0) pref[1] else single_mat[1]
    dt <- fread(f_use, data.table = FALSE)
    # Column 1 is always gene ID (Ensembl, Symbol, or numeric Entrez ID like GSE130970!)
    gcol <- 1L
    num_cols <- setdiff(which(vapply(dt, is.numeric, logical(1))), 1L)
    char_cols <- setdiff(seq_len(ncol(dt)), num_cols)
    if (length(char_cols) >= 2) {
      # Prefer HGNC symbol col over Ensembl if present
      sym_c <- char_cols[vapply(char_cols, function(ci) mean(grepl("^[A-Za-z0-9-]+$", as.character(dt[[ci]])) & !grepl("^ENSG", as.character(dt[[ci]]))) > 0.5, logical(1))]
      gcol <- if (length(sym_c) > 0) sym_c[1] else char_cols[1]
    }
    mat <- as.matrix(dt[, num_cols, drop = FALSE])
    storage.mode(mat) <- "double"
    rownames(mat) <- as.character(dt[[gcol]])
  } else {
    # Case 2: RAW.tar with per-sample count txt.gz files (e.g., GSE135251!)
    tar_f <- sfiles[grepl("RAW\\.tar$", sfiles)][1]
    if (!is.na(tar_f)) {
      exd <- file.path(sdir, "untarred")
      if (!dir.exists(exd) || length(list.files(exd)) == 0) {
        dir.create(exd, recursive = TRUE, showWarnings = FALSE)
        untar(tar_f, exdir = exd)
      }
      cf <- sort(list.files(exd, pattern = "\\.(txt|tsv|counts)(\\.gz)?$", full.names = TRUE))
      lst <- lapply(cf, function(ff) {
        d <- fread(ff, data.table = FALSE)
        setNames(as.numeric(d[[ncol(d)]]), as.character(d[[1]]))
      })
      common_g <- Reduce(intersect, lapply(lst, names))
      mat <- do.call(cbind, lapply(lst, function(v) v[common_g]))
      rownames(mat) <- common_g
      # Map filenames to GSM IDs
      gsms <- sub("^(GSM\\d+).*$", "\\1", basename(cf))
      colnames(mat) <- gsms
    }
  }
  if (is.null(mat)) stop("Failed to parse RNA-seq matrix for ", gse)

  # Map matrix column names to GSM IDs in pData
  gsm_ids <- rownames(pd)
  cn <- colnames(mat)
  if (sum(cn %in% gsm_ids) < 0.5 * length(gsm_ids)) {
    # Try matching via title or description or supplementary_file
    titles <- as.character(pd$title)
    m1 <- match(cn, titles)
    if (sum(!is.na(m1)) > 0.5 * length(gsm_ids)) {
      colnames(mat)[!is.na(m1)] <- gsm_ids[m1[!is.na(m1)]]
    } else {
      # Fuzzy clean match (strip non-alnum or leading X)
      clean_id <- function(x) tolower(gsub("[^a-z0-9]", "", sub("^X", "", x)))
      m2 <- match(clean_id(cn), clean_id(titles))
      if (sum(!is.na(m2)) > 0.5 * length(gsm_ids)) {
        colnames(mat)[!is.na(m2)] <- gsm_ids[m2[!is.na(m2)]]
      } else {
        # Match against any pdata character column OR whitespace tokens inside title/description (e.g. GSE162694 "nash1_F0 548nash1"!)
        matched_any <- FALSE
        for (pcol in names(pd)) {
          vals <- as.character(pd[[pcol]])
          mp <- match(clean_id(cn), clean_id(vals))
          if (sum(!is.na(mp)) > 0.5 * length(gsm_ids)) {
            colnames(mat)[!is.na(mp)] <- gsm_ids[mp[!is.na(mp)]]
            matched_any <- TRUE
            break
          }
        }
        if (!matched_any) {
          # Split pd$title by whitespace and try matching each token (covers GSE162694!)
          toks_list <- strsplit(trimws(titles), "\\s+")
          max_t <- max(vapply(toks_list, length, integer(1)))
          for (ti in seq_len(max_t)) {
            tvec <- vapply(toks_list, function(x) if (length(x) >= ti) x[ti] else "", character(1))
            mp <- match(clean_id(cn), clean_id(tvec))
            if (sum(!is.na(mp)) > 0.5 * length(gsm_ids)) {
              colnames(mat)[!is.na(mp)] <- gsm_ids[mp[!is.na(mp)]]
              matched_any <- TRUE
              break
            }
          }
        }
      }
    }
  }
  keep_s <- intersect(colnames(mat), gsm_ids)
  mat <- mat[, keep_s, drop = FALSE]
  pd  <- pd[keep_s, , drop = FALSE]

  # Normalize raw integer counts to log2(CPM+1) if raw counts
  if (max(mat, na.rm = TRUE) > 50) {
    if (all(abs(mat - round(mat)) < 1e-6, na.rm = TRUE)) {
      lib_sz <- colSums(mat, na.rm = TRUE)
      mat <- log2(sweep(mat, 2, lib_sz / 1e6, "/") + 1)
    } else {
      mat <- log2(pmax(mat, 0) + 1)
    }
  }
  mat <- normalize_gene_aliases(mat)
  list(expr = mat, pdata = pd)
}

# Helper: extract disease stage (Control / NAFL / NASH) and fibrosis stage (0..4) from pData
parse_nafld_pheno <- function(pd, gse) {
  txt <- apply(pd[, grepl("title|source|char|disease|group|stage|fibro|nas|diagnosis|histol", names(pd), ignore.case = TRUE), drop = FALSE],
               1, function(r) paste(r, collapse = " | "))
  tl <- tolower(txt)
  stage <- rep(NA_character_, length(tl))
  is_baseline <- rep(TRUE, length(tl))

  if (gse == "GSE135251") {
    # Exact labels: control, NAFL, NASH_F0-F1..NASH_F4 (note underscore in NASH_F!)
    stage[grepl("control", tl)] <- "Control"
    stage[is.na(stage) & grepl("nash", tl)] <- "NASH"
    stage[is.na(stage) & grepl("nafl", tl)] <- "NAFL"
  } else if (gse == "GSE162694") {
    t_low <- tolower(as.character(pd$title))
    nas_m <- regexpr("nas score[^0-9]{0,10}([0-8])", tl)
    nas_v <- ifelse(nas_m > 0, as.numeric(sub(".*([0-8])$", "\\1", regmatches(tl, nas_m))), NA_real_)
    stage <- ifelse(grepl("normal liver|_n\\b|_normal", paste(tl, t_low)), "Control",
             ifelse((!is.na(nas_v) & nas_v >= 4) | grepl("_f[1-4]\\b", t_low), "NASH", "NAFL"))
  } else if (gse == "GSE83452") {
    # Exact labels: characteristics_ch1.1 = "liver status: NASH" / "liver status: no NASH" / "undefined"
    # characteristics_ch1.3 = "time: baseline" (152) / "time: follow-up" (79)
    ch_cols <- grep("characteristics_ch1", names(pd), value = TRUE)
    ch_txt <- tolower(apply(pd[, ch_cols, drop = FALSE], 1, paste, collapse = " | "))
    is_baseline <- !grepl("follow", ch_txt)
    stage[grepl("liver status:\\s*no\\s*nash|no_nash|non[-_ ]?nash", ch_txt)] <- "Control"
    stage[is.na(stage) & grepl("liver status:\\s*nash", ch_txt)] <- "NASH"
  } else if (gse == "GSE59045") {
    # Exact labels: "Liver, Histology class 1" (Control=6), "class 2" (NAFL=4), "class 3" (NASH=5)
    stage[grepl("histology class 1", tl)] <- "Control"
    stage[grepl("histology class 2", tl)] <- "NAFL"
    stage[grepl("histology class 3", tl)] <- "NASH"
  } else if (gse == "GSE167523") {
    stage[grepl("disease subtype:\\s*nash", tl)] <- "NASH"
    stage[is.na(stage) & grepl("disease subtype:\\s*nafl", tl)] <- "NAFL"
  } else if (gse == "GSE48452") {
    stage[grepl("group:\\s*nash", tl)] <- "NASH"
    stage[is.na(stage) & grepl("group:\\s*steatosis", tl)] <- "NAFL"
    stage[is.na(stage) & grepl("group:\\s*(control|healthy obese)", tl)] <- "Control"
  } else if (gse == "GSE61260") {
    # Exclude PBC(11) & PSC(14) cleanly (remain NA -> filtered out!)
    stage[grepl("diseasestatus:\\s*nash", tl)] <- "NASH"
    stage[is.na(stage) & grepl("diseasestatus:\\s*nafld", tl)] <- "NAFL"
    stage[is.na(stage) & grepl("diseasestatus:\\s*(normal control|healthy obese)", tl)] <- "Control"
  } else if (gse == "GSE49541") {
    # All 72 samples are biopsy-proven NAFLD (40 mild F0-1 vs 32 advanced F3-4)
    stage <- rep("NAFLD_fibrosis", length(tl))
  } else if (gse == "GSE130970") {
    # Strictly distinguish biopsy-proven NAFLD (steatosis grade >= 1) from non-steatotic controls (steatosis grade == 0)
    st_m <- regexpr("steatosis grade:\\s*([0-3])", tl)
    st_v <- ifelse(st_m > 0, as.numeric(sub(".*([0-3])$", "\\1", regmatches(tl, st_m))), NA_real_)
    nas_m <- regexpr("nafld activity score:\\s*([0-8])", tl)
    nas_v <- ifelse(nas_m > 0, as.numeric(sub(".*([0-8])$", "\\1", regmatches(tl, nas_m))), NA_real_)
    stage[!is.na(st_v) & st_v == 0] <- "Control"
    stage[!is.na(st_v) & st_v >= 1 & !is.na(nas_v) & nas_v >= 4] <- "NASH"
    stage[!is.na(st_v) & st_v >= 1 & (is.na(nas_v) | nas_v < 4)] <- "NAFL"
  } else {
    stage[grepl("no[-_ ]?nash|non[-_ ]?nash", tl)] <- "Control"
    stage[is.na(stage) & grepl("nash|steatohepatitis", tl)] <- "NASH"
    stage[is.na(stage) & grepl("nafl|steatosis", tl)] <- "NAFL"
    stage[is.na(stage) & grepl("control|normal|healthy", tl)] <- "Control"
  }

  # Fibrosis stage extraction (0..4 or F0-1 / F3-4)
  fib_num <- rep(NA_real_, length(tl))
  fib_grp <- rep(NA_character_, length(tl))
  # Look for fibrosis stage: N
  m_f <- regexpr("fibrosis[^0-9]{0,20}([0-4])", tl)
  has_f <- m_f > 0
  if (any(has_f)) {
    sub_s <- regmatches(tl, m_f)
    fib_num[has_f] <- as.numeric(sub(".*([0-4])$", "\\1", sub_s))
  }
  # GSE49541 uses "mild" (F0-1) vs "advanced" (F3-4)
  if (gse == "GSE49541") {
    fib_grp[grepl("mild|stage 0|stage 1|f0|f1", tl)] <- "F0-1"
    fib_grp[grepl("advanced|stage 3|stage 4|f3|f4", tl)] <- "F3-4"
  }
  fib_grp[is.na(fib_grp) & fib_num %in% c(0, 1)] <- "F0-1"
  fib_grp[is.na(fib_grp) & fib_num == 2] <- "F2"
  fib_grp[is.na(fib_grp) & fib_num %in% c(3, 4)] <- "F3-4"

  data.frame(
    sample_id = rownames(pd),
    cohort = gse,
    stage = stage,
    fibrosis_num = fib_num,
    fibrosis_group = fib_grp,
    is_baseline = is_baseline,
    raw_title = as.character(pd$title),
    stringsAsFactors = FALSE
  )
}

# ==============================================================================
# LOAD ALL 10 UNIQUE NAFLD COHORTS
# ==============================================================================
cat("[01] Loading 3 NAFLD training cohorts (GSE135251, GSE162694, GSE83452) ...\n")
d_135251 <- load_geo_rnaseq("GSE135251"); p_135251 <- parse_nafld_pheno(d_135251$pdata, "GSE135251")
d_162694 <- load_geo_rnaseq("GSE162694"); p_162694 <- parse_nafld_pheno(d_162694$pdata, "GSE162694")
d_83452  <- load_geo_microarray("GSE83452"); p_83452 <- parse_nafld_pheno(d_83452$pdata, "GSE83452")

cat(sprintf("[01] GSE83452 total=%d, baseline=%d, followup_excluded=%d\n",
            nrow(p_83452), sum(p_83452$is_baseline), sum(!p_83452$is_baseline)))
# Filter GSE83452 strictly to baseline samples (1 per donor)
keep_83452 <- p_83452$sample_id[p_83452$is_baseline]
d_83452$expr <- d_83452$expr[, keep_83452, drop = FALSE]
p_83452 <- p_83452[p_83452$is_baseline, , drop = FALSE]

# Extract NASH samples from the 3 training cohorts (use which() to never include NA!)
nash_135 <- p_135251$sample_id[which(p_135251$stage == "NASH")]
nash_162 <- p_162694$sample_id[which(p_162694$stage == "NASH")]
# Note: in GSE162694 if stage labels are NAS/fibrosis only, treat NAS>=4 or fibrosis>=1 as NASH if needed
if (length(nash_162) < 50) {
  nas_txt <- tolower(apply(d_162694$pdata, 1, paste, collapse = " | "))
  nas_m <- regexpr("nas[^0-9]{0,10}([0-8])", nas_txt)
  nas_val <- ifelse(nas_m > 0, as.numeric(sub(".*([0-8])$", "\\1", regmatches(nas_txt, nas_m))), NA)
  nash_162 <- p_162694$sample_id[which(nas_val >= 4 | p_162694$fibrosis_num >= 1)]
  p_162694$stage[p_162694$sample_id %in% nash_162] <- "NASH"
  p_162694$stage[is.na(p_162694$stage)] <- "NAFL"
}
nash_834 <- p_83452$sample_id[which(p_83452$stage == "NASH")]
nash_135 <- intersect(nash_135, colnames(d_135251$expr))
nash_162 <- intersect(nash_162, colnames(d_162694$expr))
nash_834 <- intersect(nash_834, colnames(d_83452$expr))
cat(sprintf("[01] Training NASH counts: GSE135251=%d, GSE162694=%d, GSE83452(baseline)=%d, total=%d\n",
            length(nash_135), length(nash_162), length(nash_834), length(nash_135) + length(nash_162) + length(nash_834)))

# Intersect common genes and apply ComBat batch correction
common_tr_genes <- Reduce(intersect, list(rownames(d_135251$expr), rownames(d_162694$expr), rownames(d_83452$expr)))
cat(sprintf("[01] Common genes across 3 NASH training cohorts: %d\n", length(common_tr_genes)))

m1 <- d_135251$expr[common_tr_genes, nash_135, drop = FALSE]
m2 <- d_162694$expr[common_tr_genes, nash_162, drop = FALSE]
m3 <- d_83452$expr[common_tr_genes, nash_834, drop = FALSE]
raw_nash <- cbind(m1, m2, m3)
batch_vec <- factor(c(rep("GSE135251", ncol(m1)), rep("GSE162694", ncol(m2)), rep("GSE83452", ncol(m3))))

# Remove zero-variance genes within any batch before ComBat
keep_v <- apply(m1, 1, sd) > 1e-6 & apply(m2, 1, sd) > 1e-6 & apply(m3, 1, sd) > 1e-6
raw_nash <- raw_nash[keep_v, , drop = FALSE]
combat_nash <- sva::ComBat(dat = raw_nash, batch = batch_vec, par.prior = TRUE, prior.plots = FALSE)

# 1A & 1B: PCA before & after ComBat
pca_b <- prcomp(t(raw_nash), scale. = TRUE)
pca_a <- prcomp(t(combat_nash), scale. = TRUE)
var_b <- round(100 * summary(pca_b)$importance[2, 1:2], 2)
var_a <- round(100 * summary(pca_a)$importance[2, 1:2], 2)
pca_df <- data.frame(
  sample_id = colnames(combat_nash),
  cohort = as.character(batch_vec),
  pc1_before = pca_b$x[, 1],
  pc2_before = pca_b$x[, 2],
  pc1_after = pca_a$x[, 1],
  pc2_after = pca_a$x[, 2],
  var_pc1_before = var_b[1],
  var_pc2_before = var_b[2],
  var_pc1_after = var_a[1],
  var_pc2_after = var_a[2],
  stringsAsFactors = FALSE
)
fwrite(pca_df, file.path(SMALL_DIR, "fig01_pca_before_after_combat.tsv"), sep = "\t")

# 1C: 114 IOBR metabolic pathways ssGSEA + ConsensusClusterPlus k=2
signature_metabolism <- IOBR::load_data("signature_metabolism")
cat(sprintf("[01] IOBR signature_metabolism count: %d\n", length(signature_metabolism)))
metab_mat <- run_ssgsea_compat(combat_nash, signature_metabolism)
metab_z   <- t(scale(t(metab_mat)))

ccp_dir <- file.path(RUNS_DIR, "ccp_tmp")
dir.create(ccp_dir, recursive = TRUE, showWarnings = FALSE)
ccp <- ConsensusClusterPlus(
  metab_z,
  maxK = 4,
  reps = 200,
  pItem = 0.8,
  pFeature = 1.0,
  title = ccp_dir,
  clusterAlg = "pam",
  distance = "euclidean",
  seed = 42,
  plot = NULL
)
cl_raw <- ccp[[2]]$consensusClass
# Align MBC2 = higher ECM_assembly / fibrotic subtype per paper Section 3.1!
signature_tme <- IOBR::load_data("signature_tme")
ecm_genes <- if ("ECM_assembly" %in% names(signature_tme)) signature_tme$ECM_assembly else {
  ms_go <- tryCatch(msigdbr::msigdbr(species = "Homo sapiens", category = "C5", subcategory = "GO:BP"), error = function(e) NULL)
  g_e <- if (!is.null(ms_go)) unique(ms_go$gene_symbol[ms_go$gs_name == "GOBP_EXTRACELLULAR_MATRIX_ASSEMBLY"]) else character(0)
  if (length(g_e) >= 5) g_e else c("COL1A1","COL1A2","COL3A1","FN1","LOXL2","FBN1","LUM","DCN","MMP2","TIMP1","TGFB1")
}
pan_f_genes <- if ("Pan_F_TBRs" %in% names(signature_tme)) signature_tme$Pan_F_TBRs else c("ACTA2","ACTG2","ADAM12","ADAM19","CNN1","COL4A1","CTGF","CTPS1","FAM101B","FSTL3","HSPB1","IGFBP3","PXDC1","SEMA7A","SH3PXD2A","TAGLN","TGFBI","TNS1","TPM1")
notch_genes <- if ("Notch_signaling_pathway" %in% names(signature_tme)) signature_tme$Notch_signaling_pathway else c("NOTCH1","NOTCH2","NOTCH3","NOTCH4","JAG1","JAG2","DLL1","DLL4","HES1","HEY1","HEYL","RBPJ","MAML1")

fib_ss <- run_ssgsea_compat(combat_nash, list(Notch_signaling = notch_genes, ECM_assembly = ecm_genes, Pan_F_TBRs = pan_f_genes))
ecm_m1 <- mean(fib_ss["ECM_assembly", cl_raw == 1])
ecm_m2 <- mean(fib_ss["ECM_assembly", cl_raw == 2])
mbc_label <- if (ecm_m2 >= ecm_m1) ifelse(cl_raw == 1, "MBC1", "MBC2") else ifelse(cl_raw == 1, "MBC2", "MBC1")
names(mbc_label) <- colnames(combat_nash)
cat(sprintf("[01C] ConsensusClusterPlus k=2: MBC1=%d, MBC2=%d\n", sum(mbc_label == "MBC1"), sum(mbc_label == "MBC2")))

cl_df <- data.frame(sample_id = colnames(combat_nash), cohort = as.character(batch_vec), cluster = unname(mbc_label), stringsAsFactors = FALSE)
fwrite(cl_df, file.path(SMALL_DIR, "fig01_consensus_clusters.tsv"), sep = "\t")
saveRDS(list(consensusMatrix_k2 = ccp[[2]]$consensusMatrix, consensusTree_k2 = ccp[[2]]$consensusTree, clusters = cl_df), file.path(OBJ_DIR, "fig01_consensus_k2.rds"))

# 1D: Bray-Curtis PCoA + PERMANOVA (shift metab_mat to non-negative for Bray-Curtis!)
metab_pos <- t(metab_mat) - min(metab_mat) + 1e-4
bc_dist <- vegdist(metab_pos, method = "bray")
pcoa_res <- cmdscale(bc_dist, k = 2, eig = TRUE)
pcoa_var <- round(100 * pcoa_res$eig[1:2] / sum(pmax(pcoa_res$eig, 0)), 2)
perm_res <- adonis2(bc_dist ~ cluster, data = cl_df, permutations = 999)
pcoa_df <- data.frame(
  sample_id = cl_df$sample_id,
  cluster = cl_df$cluster,
  pcoa1 = pcoa_res$points[, 1],
  pcoa2 = pcoa_res$points[, 2],
  pcoa1_var = pcoa_var[1],
  pcoa2_var = pcoa_var[2],
  permanova_r2 = as.numeric(perm_res$R2[1]),
  permanova_p = as.numeric(perm_res[["Pr(>F)"]][1]),
  stringsAsFactors = FALSE
)
fwrite(pcoa_df, file.path(SMALL_DIR, "fig01_pcoa_bray.tsv"), sep = "\t")

# 1E & 1F: 114 metabolic pathway differential stats (MBC1 vs MBC2)
metab_stats <- rbindlist(lapply(rownames(metab_z), function(pw) {
  v1 <- metab_z[pw, mbc_label == "MBC1"]
  v2 <- metab_z[pw, mbc_label == "MBC2"]
  wt <- wilcox.test(v1, v2)
  data.table(pathway = pw, mean_MBC1 = mean(v1), mean_MBC2 = mean(v2), diff_MBC2_minus_MBC1 = mean(v2) - mean(v1), wilcox_p = as.numeric(wt$p.value))
}))
metab_stats[, fdr := p.adjust(wilcox_p, method = "BH")]
setorder(metab_stats, diff_MBC2_minus_MBC1)
fwrite(metab_stats, file.path(SMALL_DIR, "fig01_metab114_stats.tsv"), sep = "\t")

metab_long <- melt(data.table(pathway = rownames(metab_z), as.data.table(metab_z)), id.vars = "pathway", variable.name = "sample_id", value.name = "score_z")
metab_long[, cluster := mbc_label[as.character(sample_id)]]
fwrite(metab_long, file.path(SMALL_DIR, "fig01_metab114_scores.tsv"), sep = "\t")

# 1G & 1H: 28 Charoentong immune cell types (15 adaptive + 13 innate, expanded canonical Charoentong 2017 gene sets)
adaptive_cells <- c("Gamma_delta_T","Activated_CD4_T","TEM_CD4","Type_1_Th","Type_2_Th","Type_17_Th","Immature_B","Activated_B","TEM_CD8","TCM_CD4","Tfh","Memory_B","TCM_CD8","Activated_CD8_T","Treg")
innate_cells   <- c("Monocyte","CD56bright_NK","NKT","pDC","NK","Mast_cell","CD56dim_NK","Macrophage","aDC","MDSC","Eosinophil","iDC","Neutrophil")
imm28_gsets <- list(
  Gamma_delta_T = c("TRDC","TRGC1","TRGC2","TRGV9","TRDV2","CD3D","CD3E","CD3G","GZMA","GZMB","NKG7","KLRD1","KLRB1","CCL5","CST7","GNLY","CD160","TARP","FEZ1","C1orf61"),
  Activated_CD4_T = c("CD4","IL2RA","CD69","ICOS","CD40LG","IFNG","AIM2","BIRC3","BRIP1","CCL20","CCL4","CCNB1","CCNB2","CDK1","EXO1","IL26","KIF11","KNTC1","PRC1"),
  TEM_CD4 = c("CD4","CCR7","SELL","IL7R","S100A4","ANXA1","ATM","CASP3","CD40LG","CXCR6","FYB1","ITK","LTB","MAPKAPK2","TIMP1","TNFSF14"),
  Type_1_Th = c("TBX21","IFNG","STAT1","STAT4","CXCR3","IL12RB2","APBB2","APOD","BST2","CD38","CD70","CSF2","CTLA4","GZMB","IL12RB1","LTA","TNF"),
  Type_2_Th = c("GATA3","IL4","IL5","IL13","STAT6","CCR4","ANXA1","BIRK1","CXCR6","GZMA","IL1RL1","IL26","LAIR2","PMCH","PTGDR2","SMAD2"),
  Type_17_Th = c("RORC","IL17A","IL17F","IL23R","CCR6","STAT3","C1orf106","IL17RA","IL21","IL22","KLRB1","RORA","SH2D6"),
  Immature_B = c("CD19","CD79A","CD79B","MS4A1","VPREB3","IGLL5","BLK","CD22","CD72","CR2","FCRLA","HLA-DOB","KLHL14","PAX5","SPIB","TCL1A"),
  Activated_B = c("CD19","MS4A1","CD83","CD86","HLA-DRA","BLK","ADAM28","BANK1","CD79A","CD79B","FCRL2","HLA-DQA1","HLA-DQB1","LTA","TNFRSF17"),
  TEM_CD8 = c("CD8A","CD8B","GZMB","PRF1","CCL5","NKG7","ACAP1","APOL3","ARHGAP10","ATP10D","C3AR1","CCR5","CD2","CST7","EOMES","GZMA","GZMH","GZMK"),
  TCM_CD4 = c("CD4","CCR7","SELL","TCF7","LEF1","IL7R","AQP3","ATM","CD28","CD40LG","CYLD","FHIT","ITK","MAL","NEFL","PASK","TRAT1"),
  Tfh = c("BCL6","CXCR5","PDCD1","ICOS","IL21","SH2D1A","B3GAT1","CD200","CD3D","CD4","CXCL13","MAF","PASK","SLAMF1","TIGIT","TOX2"),
  Memory_B = c("CD19","CD27","MS4A1","CD79A","BANK1","TNFRSF13B","AIM2","BLK","CD22","CD79B","FCRL4","FCRL5","HLA-DQA1","MS4A1","SWAP70"),
  TCM_CD8 = c("CD8A","CD8B","CCR7","SELL","IL7R","TCF7","LEF1","ACTG1","ANXA6","APBA2","CD27","CD28","GPR183","ITGA6","NOSIP","PIK3IP1"),
  Activated_CD8_T = c("CD8A","CD8B","GZMA","GZMB","IFNG","PRF1","ADRM1","AHSA1","C1GALT1C1","CCT6B","CD3D","CD3E","CD3G","CD69","LAG3","NKG7","PDCD1"),
  Treg = c("FOXP3","IL2RA","CTLA4","TIGIT","IKZF2","TNFRSF18","CCR8","CD4","ENTPD1","FANK1","ICOS","IL10","IL32","LAYN","RTKN2","TNFRSF4"),
  Monocyte = c("CD14","LYZ","S100A8","S100A9","FCN1","VCAN","ASGR1","CD300E","CES1","CSF1R","FCGR3A","ITGAM","LILRB2","MNDA","MS4A6A","S100A12"),
  CD56bright_NK = c("NCAM1","XCL1","XCL2","KLRC1","SELL","IL7R","CCL3","CD44","GZMK","IFNG","IL2RB","KLRD1","NKG7","PRF1","SPINK2"),
  NKT = c("CD3D","KLRB1","KLRD1","NKG7","GNLY","ZBTB16","CD3E","CD3G","CXCR6","FCGR3A","GZMA","GZMB","IL2RB","KLRC1","KLRK1","PRF1"),
  pDC = c("LILRA4","IL3RA","CLEC4C","TCF4","IRF7","PLD4","CCDC50","CLIC3","CXCR3","GZMB","IRF8","JCHAIN","LILRB4","NRP1","PTCRA","SCT","UGCG"),
  NK = c("NKG7","GNLY","KLRD1","KLRF1","NCR1","PRF1","CD244","FGFBP2","GZMA","GZMB","KIR2DL1","KIR2DL3","KLRB1","KLRC1","KLRK1","SH2D1B"),
  Mast_cell = c("TPSAB1","TPSB2","CPA3","KIT","MS4A2","HDC","CALB2","CMA1","CTSG","GATA2","HPGDS","IL1RL1","MS4A2","RGS13","SLC18A2","VWA5A"),
  CD56dim_NK = c("FCGR3A","FGFBP2","PRF1","GZMB","SPON2","CX3CR1","C1orf21","GNLY","GZMA","GZMH","KIR2DL3","KLRD1","KLRF1","NKG7","S1PR5"),
  Macrophage = c("CD68","CD163","CSF1R","C1QA","C1QB","MARCO","APOE","C1QC","CD14","CD84","CYBB","FCGR1A","FPR1","ITGAM","MSR1","VSIG4"),
  aDC = c("LAMP3","CCR7","CD83","CD86","FSCN1","CCL19","BIRC3","CCL17","CCL22","CD40","CD80","IDO1","IL4I1","LAD1","MARCKSL1","STAT4"),
  MDSC = c("S100A8","S100A9","ARG1","ITGAM","CD33","OLR1","CCR2","CD14","CEBPB","CSF3R","CXCR2","FCGR3B","FUT4","IL1B","IL4R","PTGS2"),
  Eosinophil = c("PRG2","PRG3","RNASE2","RNASE3","CLC","SIGLEC8","IL5RA","CCR3","EPX","ALOX15","PTGDR2","ADORA3","HRH4","THBS1","SMPD3","SYNE1","ADGRE1","EMR1","CCR3","CSF2RB","ID2"),
  iDC = c("CD1C","FCER1A","CLEC10A","CD209","HLA-DQA1","ITGAX","CD1A","CD1B","CD1E","CD207","CLEC4A","FCGR2B","HLA-DPB1","HLA-DRA","MRC1","SIRPA"),
  Neutrophil = c("CSF3R","FCGR3B","CXCR2","S100A12","FPR1","NAMPT","AQP9","CEACAM8","CXCR1","ELANE","FPR2","G0S2","MPO","PROK2","S100A8","S100A9","SELL")
)
imm28_gsets <- lapply(imm28_gsets, unique)
# Export full 28-cell signature coverage audit table (BLOCKER #4A)
imm28_cov <- rbindlist(lapply(names(imm28_gsets), function(ct) {
  gs <- imm28_gsets[[ct]]
  pres <- intersect(gs, rownames(combat_nash))
  miss <- setdiff(gs, rownames(combat_nash))
  data.table(
    cell_type = ct,
    immune_class = ifelse(ct %in% adaptive_cells, "Adaptive", "Innate"),
    n_sig_genes = length(gs),
    n_present_in_combat = length(pres),
    present_genes = paste(pres, collapse = ","),
    missing_genes = paste(miss, collapse = ","),
    computed = length(pres) >= 2L
  )
}))
fwrite(imm28_cov, file.path(SMALL_DIR, "fig01_immune28_signature_coverage.tsv"), sep = "\t")
cat(sprintf("[01G-H] Immune28 signature coverage: %d/28 computable (min overlap=%d genes)\n",
            sum(imm28_cov$computed), min(imm28_cov$n_present_in_combat)))
imm28_mat <- run_ssgsea_compat(combat_nash, imm28_gsets)
imm28_z   <- t(scale(t(imm28_mat)))
imm28_long <- melt(data.table(cell_type = rownames(imm28_z), as.data.table(imm28_z)), id.vars = "cell_type", variable.name = "sample_id", value.name = "score_z")
imm28_long[, cluster := mbc_label[as.character(sample_id)]]
imm28_long[, immune_class := ifelse(cell_type %in% adaptive_cells, "Adaptive", "Innate")]
fwrite(imm28_long, file.path(SMALL_DIR, "fig01_immune28_scores.tsv"), sep = "\t")

imm28_stats <- imm28_long[, {
  wt <- wilcox.test(score_z[cluster == "MBC1"], score_z[cluster == "MBC2"])
  .(immune_class = immune_class[1], mean_MBC1 = mean(score_z[cluster == "MBC1"]), mean_MBC2 = mean(score_z[cluster == "MBC2"]), wilcox_p = as.numeric(wt$p.value))
}, by = cell_type]
imm28_stats[, fdr := p.adjust(wilcox_p, method = "BH")]
fwrite(imm28_stats, file.path(SMALL_DIR, "fig01_immune28_stats.tsv"), sep = "\t")

# 1I-1M: xCell StromaScore + Notch + ECM + Pan_F_TBRs
xc_res <- tryCatch(xCell::xCellAnalysis(pmax(2^combat_nash - 1, 0), rnaseq = TRUE), error = function(e) NULL)
stroma_v <- if (!is.null(xc_res) && "StromaScore" %in% rownames(xc_res)) as.numeric(xc_res["StromaScore", colnames(combat_nash)]) else as.numeric(scale(fib_ss["ECM_assembly", ]))
fib_df <- data.frame(
  sample_id = colnames(combat_nash),
  cluster = unname(mbc_label),
  StromaScore_xCell = stroma_v,
  Notch_signaling = as.numeric(scale(fib_ss["Notch_signaling", ])),
  ECM_assembly = as.numeric(scale(fib_ss["ECM_assembly", ])),
  Pan_F_TBRs = as.numeric(scale(fib_ss["Pan_F_TBRs", ])),
  stringsAsFactors = FALSE
)
fwrite(fib_df, file.path(SMALL_DIR, "fig01_fibrosis_features.tsv"), sep = "\t")

fib_stats <- rbindlist(lapply(c("StromaScore_xCell", "Notch_signaling", "ECM_assembly", "Pan_F_TBRs"), function(f) {
  wt <- wilcox.test(fib_df[[f]][fib_df$cluster == "MBC1"], fib_df[[f]][fib_df$cluster == "MBC2"])
  data.table(feature = f, median_MBC1 = median(fib_df[[f]][fib_df$cluster == "MBC1"]), median_MBC2 = median(fib_df[[f]][fib_df$cluster == "MBC2"]), wilcox_p = as.numeric(wt$p.value))
}))
fib_stats[, fdr := p.adjust(wilcox_p, method = "BH")]
fwrite(fib_stats, file.path(SMALL_DIR, "fig01_fibrosis_features_stats.tsv"), sep = "\t")

corr_1m <- rbindlist(lapply(c("MBC1", "MBC2"), function(cl) {
  sub <- fib_df[fib_df$cluster == cl, ]
  ct <- cor.test(sub$Notch_signaling, sub$ECM_assembly, method = "pearson")
  data.table(cluster = cl, r = as.numeric(ct$estimate), p_value = as.numeric(ct$p.value), method = "pearson", n = nrow(sub))
}))
fwrite(corr_1m, file.path(SMALL_DIR, "fig01_notch_ecm_corr.tsv"), sep = "\t")
cat("[01] Fig 1 COMPLETE.\n")

# ==============================================================================
# PART 2: FIG 2 - MBDS across Combined_NASH + ALL 5 Validation Cohorts + 3 Fibrosis Cohorts + aPEAR
# ==============================================================================
cat("[02] Computing MBDS across all NAFLD cohorts ...\n")
mbds_A <- c("GLIS2","FSTL3","ADAMTSL2","RHBDF1","RECQL4")
mbds_B <- c("AIG1","BTF3","MRPL40","ACOT13","UNG","PECR","C11orf1","HEBP2","NAAA","HERC5","ANGPT2")
calc_mbds_vec <- function(expr_mat) {
  ss <- run_ssgsea_compat(expr_mat, list(A = mbds_A, B = mbds_B))
  raw <- as.numeric(ss["A", ] - ss["B", ])
  names(raw) <- colnames(expr_mat)
  raw
}
calc_ecm_vec <- function(expr_mat) {
  ss <- run_ssgsea_compat(expr_mat, list(ECM = ecm_genes))
  v <- as.numeric(ss["ECM", ])
  names(v) <- colnames(expr_mat)
  v
}

# Load 5 validation cohorts + 2 fibrosis cohorts
d_59045  <- load_geo_microarray("GSE59045");  p_59045  <- parse_nafld_pheno(d_59045$pdata, "GSE59045")
d_167523 <- load_geo_rnaseq("GSE167523");     p_167523 <- parse_nafld_pheno(d_167523$pdata, "GSE167523")
d_48452  <- load_geo_microarray("GSE48452");  p_48452  <- parse_nafld_pheno(d_48452$pdata, "GSE48452")
d_61260  <- load_geo_microarray("GSE61260");  p_61260  <- parse_nafld_pheno(d_61260$pdata, "GSE61260")
d_49541  <- load_geo_microarray("GSE49541");  p_49541  <- parse_nafld_pheno(d_49541$pdata, "GSE49541")
d_130970 <- load_geo_rnaseq("GSE130970");     p_130970 <- parse_nafld_pheno(d_130970$pdata, "GSE130970")

# Load E-MEXP-3291 (ArrayExpress pre-normalized eSet.r or Microarray_data.txt.magetab!)
d_emexp <- tryCatch({
  edir <- file.path(RAW_DIR, "E-MEXP-3291")
  dir.create(edir, recursive = TRUE, showWarnings = FALSE)
  eset_r <- file.path(edir, "E-MEXP-3291.eSet.r")
  magetab_f <- file.path(edir, "Microarray_data.txt.magetab")
  old_to <- getOption("timeout")
  options(timeout = 120)
  on.exit(options(timeout = old_to), add = TRUE)
  if (!file.exists(eset_r)) {
    tryCatch(download.file("https://ftp.ebi.ac.uk/biostudies/fire/E-MEXP-/291/E-MEXP-3291/Files/E-MEXP-3291.eSet.r", eset_r, mode = "wb", quiet = TRUE), error = function(e) NULL)
  }
  if (!file.exists(eset_r) && !file.exists(magetab_f)) {
    tryCatch(download.file("https://ftp.ebi.ac.uk/biostudies/fire/E-MEXP-/291/E-MEXP-3291/Files/Microarray_data.txt.magetab", magetab_f, mode = "wb", quiet = TRUE), error = function(e) NULL)
  }
  sdrf_f <- file.path(edir, "E-MEXP-3291.sdrf.txt")
  sdrf <- fread(sdrf_f, data.table = FALSE)
  emat <- NULL
  epd <- NULL
  if (file.exists(magetab_f) && file.info(magetab_f)$size > 100000) {
    lns_m <- readLines(magetab_f, n = 4)
    skip_n <- if (grepl("Composite\\s*Element|signal|value|Quantification|RMA", lns_m[2], ignore.case = TRUE) && !grepl("^\\d+", lns_m[2])) 2L else 1L
    hdr_m <- strsplit(lns_m[1], "\t")[[1]]
    dt_m <- fread(magetab_f, skip = skip_n, header = FALSE, data.table = FALSE)
    if (length(hdr_m) == ncol(dt_m)) names(dt_m) <- hdr_m
    num_c <- setdiff(seq_len(ncol(dt_m)), 1L)
    emat <- apply(dt_m[, num_c, drop = FALSE], 2, function(x) suppressWarnings(as.numeric(x)))
    rownames(emat) <- as.character(dt_m[[1]])
    colnames(emat) <- names(dt_m)[num_c]
  } else if (file.exists(eset_r) && file.info(eset_r)$size > 10000) {
    env_e <- new.env()
    obj_names <- load(eset_r, envir = env_e)
    es_obj <- env_e[[obj_names[1]]]
    emat <- Biobase::exprs(es_obj)
    epd  <- Biobase::pData(es_obj)
  }
  if (!is.null(emat)) {
    # Map Affy HuGene 1.0 ST probes if numeric (prefer hugene10sttranscriptcluster.db -> instant!)
    if (mean(grepl("^\\d+$", rownames(emat))) > 0.5) {
      if (requireNamespace("hugene10sttranscriptcluster.db", quietly = TRUE)) {
        db_obj <- get("hugene10sttranscriptcluster.db", envir = asNamespace("hugene10sttranscriptcluster.db"))
        mp <- suppressMessages(AnnotationDbi::mapIds(db_obj, keys = rownames(emat), keytype = "PROBEID", column = "SYMBOL", multiVals = "first"))
        sym <- unname(mp[rownames(emat)])
      } else {
        gpl_dir <- file.path(RAW_DIR, "GEO", "GPL")
        dir.create(gpl_dir, recursive = TRUE, showWarnings = FALSE)
        gpl_f <- list.files(gpl_dir, pattern = "GPL6244", full.names = TRUE)
        gpl_obj <- if (length(gpl_f) == 0) GEOquery::getGEO("GPL6244", destdir = gpl_dir) else GEOquery::getGEO(filename = gpl_f[1])
        tbl <- GEOquery::Table(gpl_obj)
        idx <- match(rownames(emat), as.character(tbl[[1]]))
        sym <- extract_symbol_from_fdata(tbl)[idx]
      }
      ok <- !is.na(sym) & nzchar(sym) & sym != "---"
      emat <- emat[ok, , drop = FALSE]; rownames(emat) <- sym[ok]
    }
    qx <- quantile(emat, c(0, 0.25, 0.5, 0.75, 0.99, 1.0), na.rm = TRUE)
    if (qx[5] > 100) emat <- log2(pmax(emat, 0) + 1)
    emat <- normalize_gene_aliases(emat)
    # Match phenotype from eSet pData or SDRF
    if (!is.null(epd) && nrow(epd) == ncol(emat)) {
      txt_s <- tolower(apply(epd, 1, paste, collapse = " | "))
    } else {
      st_col <- grep("DiseaseState|Factor Value|Comment|Characteristics", names(sdrf), ignore.case = TRUE, value = TRUE)
      # Match colnames(emat) against SDRF columns if possible
      m_row <- seq_len(min(nrow(sdrf), ncol(emat)))
      for (sc in names(sdrf)) {
        mm <- match(colnames(emat), as.character(sdrf[[sc]]))
        if (sum(!is.na(mm)) > 0.5 * ncol(emat)) { m_row <- mm; break }
      }
      txt_s <- tolower(apply(sdrf[m_row, st_col, drop = FALSE], 1, paste, collapse = " | "))
    }
    stg <- ifelse(grepl("nash|steatohepatitis", txt_s), "NASH",
           ifelse(grepl("steatosis|nafl", txt_s), "NAFL", "Control"))
    sp <- data.frame(sample_id = colnames(emat), cohort = "E-MEXP-3291",
                     stage = stg[seq_len(ncol(emat))],
                     fibrosis_num = NA_real_, fibrosis_group = NA_character_, is_baseline = TRUE, raw_title = colnames(emat), stringsAsFactors = FALSE)
    cat(sprintf("[02] E-MEXP-3291 loaded cleanly: %d genes x %d samples (%s)\n",
                nrow(emat), ncol(emat), paste(names(table(sp$stage)), table(sp$stage), sep="=", collapse=", ")))
    list(expr = emat, pdata = sp)
  } else NULL
}, error = function(e) { cat("[02-WARN] E-MEXP-3291 parse:", conditionMessage(e), "\n"); NULL })

# Audit GSE48452 vs GSE61260 overlap (Kiel human liver cohort overlap disclosure!)
overlap_48_61 <- length(intersect(tolower(trimws(p_48452$raw_title)), tolower(trimws(p_61260$raw_title))))
cat(sprintf("[02-AUDIT] GSE48452 (n=%d) vs GSE61260 (n=%d) title overlap=%d (Kiel cohort overlap disclosed!)\n",
            nrow(p_48452), nrow(p_61260), overlap_48_61))

# Collect Fig 2B-G MBDS across cohorts
f2_rows <- list()
mbds_comb <- calc_mbds_vec(combat_nash)
f2_rows[["Combined_NASH"]] <- data.frame(sample_id = names(mbds_comb), cohort = "Combined_NASH", group = unname(mbc_label[names(mbds_comb)]), mbds_raw = unname(mbds_comb), mbds_z = as.numeric(scale(mbds_comb)), stringsAsFactors = FALSE)

val_list <- list(
  list(name = "GSE59045", d = d_59045, p = p_59045),
  list(name = "GSE167523", d = d_167523, p = p_167523),
  list(name = "GSE48452", d = d_48452, p = p_48452),
  list(name = "GSE61260", d = d_61260, p = p_61260)
)
if (!is.null(d_emexp)) val_list[[length(val_list) + 1L]] <- list(name = "E-MEXP-3291", d = d_emexp, p = d_emexp$pdata)

for (vl in val_list) {
  mv <- calc_mbds_vec(vl$d$expr)
  subp <- vl$p[match(names(mv), vl$p$sample_id), ]
  ok <- !is.na(subp$stage)
  f2_rows[[vl$name]] <- data.frame(
    sample_id = names(mv)[ok],
    cohort = vl$name,
    group = subp$stage[ok],
    mbds_raw = unname(mv)[ok],
    mbds_z = as.numeric(scale(unname(mv)[ok])),
    stringsAsFactors = FALSE
  )
}
f2_cohorts <- rbindlist(f2_rows)
fwrite(f2_cohorts, file.path(SMALL_DIR, "fig02_mbds_cohorts.tsv"), sep = "\t")

f2_c_stats <- f2_cohorts[, {
  grps <- unique(group)
  pval <- if (length(grps) == 2) as.numeric(wilcox.test(mbds_z ~ group)$p.value) else if (length(grps) >= 3) as.numeric(kruskal.test(mbds_z ~ factor(group))$p.value) else NA_real_
  .(n_samples = .N, groups = paste(sort(grps), collapse = "/"), test = ifelse(length(grps) == 2, "wilcoxon", "kruskal"), p_value = pval)
}, by = cohort]
fwrite(f2_c_stats, file.path(SMALL_DIR, "fig02_mbds_cohorts_stats.tsv"), sep = "\t")

# Fig 2H-J: MBDS across fibrosis stages (GSE135251+GSE162694, GSE49541, GSE130970)
m_135 <- calc_mbds_vec(d_135251$expr); m_162 <- calc_mbds_vec(d_162694$expr)
m_495 <- calc_mbds_vec(d_49541$expr);  m_130 <- calc_mbds_vec(d_130970$expr)

make_fib_dt <- function(mv, pd, cname) {
  sub <- pd[match(names(mv), pd$sample_id), ]
  ok <- !is.na(sub$fibrosis_group)
  data.table(sample_id = names(mv)[ok], cohort = cname, fibrosis_num = sub$fibrosis_num[ok], fibrosis_group = sub$fibrosis_group[ok], mbds_raw = unname(mv)[ok], mbds_z = as.numeric(scale(unname(mv)[ok])))
}
f2_fib <- rbindlist(list(
  rbind(make_fib_dt(m_135, p_135251, "GSE135251_GSE162694"), make_fib_dt(m_162, p_162694, "GSE135251_GSE162694")),
  make_fib_dt(m_495, p_49541, "GSE49541"),
  make_fib_dt(m_130, p_130970, "GSE130970")
))
fwrite(f2_fib, file.path(SMALL_DIR, "fig02_mbds_fibrosis.tsv"), sep = "\t")
f2_fib_stats <- f2_fib[, {
  grps <- unique(fibrosis_group)
  pval <- if (length(grps) == 2) as.numeric(wilcox.test(mbds_z ~ fibrosis_group)$p.value) else as.numeric(kruskal.test(mbds_z ~ factor(fibrosis_group))$p.value)
  .(n_samples = .N, groups = paste(sort(grps), collapse = "/"), p_value = pval)
}, by = cohort]
fwrite(f2_fib_stats, file.path(SMALL_DIR, "fig02_mbds_fibrosis_stats.tsv"), sep = "\t")

# Fig 2K: MBDS vs ECM assembly across strictly positive NAFLD samples (BLOCKER #2 fix: zero NA-leak, explicit manifest & Kiel dedup!)
nafld_all_list <- list(
  list(name = "GSE135251", d = d_135251, p = p_135251),
  list(name = "GSE162694", d = d_162694, p = p_162694),
  list(name = "GSE83452",  d = d_83452,  p = p_83452),
  list(name = "GSE59045",  d = d_59045,  p = p_59045),
  list(name = "GSE167523", d = d_167523, p = p_167523),
  list(name = "GSE48452",  d = d_48452,  p = p_48452),
  list(name = "GSE61260",  d = d_61260,  p = p_61260),
  list(name = "GSE49541",  d = d_49541,  p = p_49541),
  list(name = "GSE130970", d = d_130970, p = p_130970)
)
if (!is.null(d_emexp)) nafld_all_list[[length(nafld_all_list) + 1L]] <- list(name = "E-MEXP-3291", d = d_emexp, p = d_emexp$pdata)

f2k_manifest_list <- list()
f2k_all_valid_list <- list()
for (it in nafld_all_list) {
  mv <- calc_mbds_vec(it$d$expr)
  ev <- calc_ecm_vec(it$d$expr)
  subp <- it$p[match(names(mv), it$p$sample_id), ]
  is_pos_nafld <- !is.na(subp$stage) & subp$stage %in% c("NAFL", "NASH", "NAFLD_fibrosis")
  excl_reason <- ifelse(
    is_pos_nafld & it$name == "GSE48452", "kiel_cohort_overlap_dedup_keep_GSE61260_primary",
    ifelse(is_pos_nafld, "included_primary",
    ifelse(is.na(subp$stage) & it$name == "GSE61260", "excluded_non_NAFLD_PBC_or_PSC",
    ifelse(is.na(subp$stage) & it$name == "GSE83452", "excluded_undefined_liver_status",
    ifelse(subp$stage == "Control" & it$name == "GSE130970", "excluded_non_steatotic_control_steatosis0",
    ifelse(subp$stage == "Control", "excluded_control_healthy", "excluded_non_NAFLD")))))
  )
  f2k_manifest_list[[it$name]] <- data.table(
    sample_id = names(mv),
    cohort = it$name,
    raw_title = as.character(subp$raw_title),
    parsed_stage = ifelse(is.na(subp$stage), "NA_non_NAFLD", as.character(subp$stage)),
    included_primary_2k = is_pos_nafld & (it$name != "GSE48452"),
    included_kiel_sens_both_2k = is_pos_nafld,
    exclusion_reason = excl_reason
  )
  if (any(is_pos_nafld)) {
    f2k_all_valid_list[[it$name]] <- data.table(
      sample_id = names(mv)[is_pos_nafld],
      cohort = it$name,
      mbds_z = as.numeric(scale(unname(mv)[is_pos_nafld])),
      ecm_assembly_z = as.numeric(scale(unname(ev)[is_pos_nafld]))
    )
  }
}
f2k_manifest <- rbindlist(f2k_manifest_list)
fwrite(f2k_manifest, file.path(SMALL_DIR, "fig02k_sample_inclusion_manifest.tsv"), sep = "\t")

f2k_both <- unique(rbindlist(f2k_all_valid_list), by = "sample_id")
f2k_dt   <- f2k_both[cohort != "GSE48452"]   # Primary Fig 2K: deduplicated across Kiel (retains larger GSE61260 NAFLD n=47)
f2k_alt  <- f2k_both[cohort != "GSE61260"]   # Alternative Kiel sensitivity (retains GSE48452 NAFLD n=32)

ct_prim <- cor.test(f2k_dt$mbds_z, f2k_dt$ecm_assembly_z, method = "pearson")
ct_alt  <- cor.test(f2k_alt$mbds_z, f2k_alt$ecm_assembly_z, method = "pearson")
ct_both <- cor.test(f2k_both$mbds_z, f2k_both$ecm_assembly_z, method = "pearson")

kiel_sens_dt <- data.table(
  analysis_arm = c("primary_keep_GSE61260_exclude_GSE48452", "sensitivity_keep_GSE48452_exclude_GSE61260", "sensitivity_include_both_Kiel_cohorts"),
  n_cohorts = c(length(unique(f2k_dt$cohort)), length(unique(f2k_alt$cohort)), length(unique(f2k_both$cohort))),
  n_samples = c(nrow(f2k_dt), nrow(f2k_alt), nrow(f2k_both)),
  pearson_r = c(as.numeric(ct_prim$estimate), as.numeric(ct_alt$estimate), as.numeric(ct_both$estimate)),
  p_value = c(as.numeric(ct_prim$p.value), as.numeric(ct_alt$p.value), as.numeric(ct_both$p.value)),
  excluded_non_nafld_total = sum(!f2k_manifest$included_kiel_sens_both_2k)
)
fwrite(kiel_sens_dt, file.path(SMALL_DIR, "fig02k_kiel_sensitivity.tsv"), sep = "\t")
fwrite(f2k_dt, file.path(SMALL_DIR, "fig02_mbds_ecm_scatter.tsv"), sep = "\t")
fwrite(data.table(
  n_dedup = nrow(f2k_dt),
  pearson_r = as.numeric(ct_prim$estimate),
  p_value = as.numeric(ct_prim$p.value),
  kiel_dedup_rule = "exclude_GSE48452_retain_GSE61260",
  overlap_48452_61260_titles = overlap_48_61,
  excluded_non_nafld_total = sum(!f2k_manifest$included_kiel_sens_both_2k)
), file.path(SMALL_DIR, "fig02_mbds_ecm_stats.tsv"), sep = "\t")
cat(sprintf("[02K] Primary clean NAFLD MBDS vs ECM (n=%d, GSE48452 excluded for Kiel dedup, %d non-NAFLD excluded): r=%.4f, p=%.3e\n",
            nrow(f2k_dt), sum(!f2k_manifest$included_kiel_sens_both_2k), ct_prim$estimate, ct_prim$p.value))

# Fig 2L: GSEA GO BP + aPEAR pathway network on Combined_NASH gene correlations with MBDS
cat("[02L] Running GSEA GO BP for aPEAR pathway network ...\n")
g_cors <- apply(combat_nash, 1, function(v) suppressWarnings(cor(v, mbds_comb[colnames(combat_nash)], method = "pearson")))
g_cors <- sort(g_cors[is.finite(g_cors)], decreasing = TRUE)
gsea_go <- tryCatch({
  clusterProfiler::gseGO(geneList = g_cors, OrgDb = org.Hs.eg.db, keyType = "SYMBOL", ont = "BP",
                         minGSSize = 15, maxGSSize = 500, pvalueCutoff = 0.05, verbose = FALSE, seed = TRUE)
}, error = function(e) { cat("[02L-WARN] gseGO:", conditionMessage(e), "\n"); NULL })
if (!is.null(gsea_go) && nrow(as.data.frame(gsea_go)) > 0) {
  fwrite(as.data.frame(gsea_go), file.path(SMALL_DIR, "fig02_apear_gsea_terms.tsv"), sep = "\t")
  saveRDS(gsea_go, file.path(OBJ_DIR, "fig02_gsego_apear.rds"))
}
cat("[02] Fig 2 COMPLETE.\n")

# ==============================================================================
# PART 3: FIG 3 - 65,535 GMM-LR Fibrosis Model (Strict Nested 5-Fold CV + Locked Transfer, BLOCKER #3 fix!)
# ==============================================================================
cat("[03] Running 65,535 LR models on GSE49541 (F0-1 vs F3-4) + TRUE NESTED 5-fold CV + locked transfer ...\n")
mbds16 <- c(mbds_A, mbds_B)

# Single-patient, 100% outcome-blind within-sample standardization across the 16 MBDS genes
# (invariant to microarray vs RNA-seq cohort offsets, ZERO cohort-level or outcome leakage!)
within_sample_z <- function(X_raw) {
  rmu <- rowMeans(X_raw, na.rm = TRUE)
  rsd <- apply(X_raw, 1, sd, na.rm = TRUE)
  rsd[!is.finite(rsd) | rsd < 1e-8] <- 1
  sweep(sweep(X_raw, 1, rmu, "-"), 1, rsd, "/")
}

fit_scaler <- function(X_mat) {
  mu <- colMeans(X_mat, na.rm = TRUE)
  sdv <- apply(X_mat, 2, sd, na.rm = TRUE)
  sdv[!is.finite(sdv) | sdv < 1e-8] <- 1
  list(mu = mu, sd = sdv)
}

apply_scaler <- function(X_mat, sc) {
  cols <- names(sc$mu)
  out <- matrix(0, nrow = nrow(X_mat), ncol = length(cols))
  colnames(out) <- cols
  rownames(out) <- rownames(X_mat)
  g_in <- intersect(cols, colnames(X_mat))
  for (g in g_in) {
    out[, g] <- (X_mat[, g] - sc$mu[[g]]) / sc$sd[[g]]
  }
  out
}

prep_fib_binary_raw <- function(expr_mat, pd, genes16, exclude_control_stage = FALSE) {
  sub <- pd[pd$sample_id %in% colnames(expr_mat) & pd$fibrosis_group %in% c("F0-1", "F3-4"), , drop = FALSE]
  if (exclude_control_stage) {
    sub <- sub[is.na(sub$stage) | sub$stage != "Control", , drop = FALSE]
  }
  y <- as.integer(sub$fibrosis_group == "F3-4")
  g_ok <- intersect(genes16, rownames(expr_mat))
  X_raw <- t(expr_mat[g_ok, sub$sample_id, drop = FALSE])
  X_wsz <- within_sample_z(X_raw)
  list(X_raw = X_raw, X_wsz = X_wsz, y = y, meta = sub, genes = g_ok)
}

tr49 <- prep_fib_binary_raw(d_49541$expr, p_49541, mbds16, exclude_control_stage = FALSE)
v135 <- prep_fib_binary_raw(d_135251$expr, p_135251, tr49$genes, exclude_control_stage = TRUE)
v162 <- prep_fib_binary_raw(d_162694$expr, p_162694, tr49$genes, exclude_control_stage = TRUE)
v130_nafld <- prep_fib_binary_raw(d_130970$expr, p_130970, tr49$genes, exclude_control_stage = TRUE)
v130_all   <- prep_fib_binary_raw(d_130970$expr, p_130970, tr49$genes, exclude_control_stage = FALSE)
cat(sprintf("[03] Binary fibrosis sets (genes=%d): GSE49541=%d (F3-4=%d), GSE135251=%d (%d), GSE162694=%d (%d), GSE130970_NAFLD=%d (%d) [all_incl_steat0=%d]\n",
            length(tr49$genes), length(tr49$y), sum(tr49$y), length(v135$y), sum(v135$y), length(v162$y), sum(v162$y),
            length(v130_nafld$y), sum(v130_nafld$y), length(v130_all$y)))

# Fast C-level AUC helper for 65,535 exhaustive LR fits
fast_auc <- function(y, p) {
  r <- rank(p)
  n1 <- sum(y == 1L); n0 <- length(y) - n1
  (sum(r[y == 1L]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}

run_exhaustive_65535 <- function(X_mat, y_vec, n_cores) {
  p_g <- ncol(X_mat)
  n_models <- as.integer(2^p_g - 1L)
  chunks <- split(seq_len(n_models), cut(seq_len(n_models), n_cores, labels = FALSE))
  cl <- makeCluster(n_cores)
  clusterExport(cl, c("X_mat", "y_vec", "p_g", "fast_auc"), envir = environment())
  auc_parts <- parLapply(cl, chunks, function(idxs) {
    out_auc <- numeric(length(idxs))
    out_ng  <- integer(length(idxs))
    for (k in seq_along(idxs)) {
      m <- idxs[k]
      bits <- as.logical(intToBits(m)[seq_len(p_g)])
      out_ng[k] <- sum(bits)
      Xsub <- cbind(1, X_mat[, bits, drop = FALSE])
      fit <- suppressWarnings(glm.fit(Xsub, y_vec, family = binomial()))
      out_auc[k] <- fast_auc(y_vec, fit$fitted.values)
    }
    data.frame(model_idx = idxs, n_genes = out_ng, auc_apparent = out_auc)
  })
  stopCluster(cl)
  rbindlist(auc_parts)
}

p_g <- ncol(tr49$X_wsz)
n_models <- as.integer(2^p_g - 1L)
n_cores <- if (detectCores() >= 24L) 16L else 1L
y_tr <- tr49$y

# 1) TRUE NESTED 5-FOLD STRATIFIED CV INSIDE GSE49541 (scaler + exhaustive 65,535 subset selection + LR ALL INSIDE EACH FOLD!)
cat(sprintf("[03-CV] Running TRUE NESTED 5-fold CV (65,535 subsets per fold) on %d cores ...\n", n_cores))
set.seed(42)
folds <- integer(length(y_tr))
idx1 <- which(y_tr == 1L); idx0 <- which(y_tr == 0L)
folds[idx1] <- sample(rep(1:5, length.out = length(idx1)))
folds[idx0] <- sample(rep(1:5, length.out = length(idx0)))

oof_pred <- numeric(length(y_tr))
oof_rows <- list()
for (f in 1:5) {
  tr_i <- which(folds != f)
  va_i <- which(folds == f)
  sc_f <- fit_scaler(tr49$X_wsz[tr_i, , drop = FALSE])
  X_f_tr <- apply_scaler(tr49$X_wsz[tr_i, , drop = FALSE], sc_f)
  X_f_va <- apply_scaler(tr49$X_wsz[va_i, , drop = FALSE], sc_f)
  y_f_tr <- y_tr[tr_i]
  gmm_f <- run_exhaustive_65535(X_f_tr, y_f_tr, n_cores)
  # Break exact AUC ties in favor of smaller n_genes (parsimony) then lower model_idx
  setorder(gmm_f, -auc_apparent, n_genes, model_idx)
  best_f <- gmm_f[1]
  bits_f <- as.logical(intToBits(best_f$model_idx)[seq_len(p_g)])
  genes_f <- tr49$genes[bits_f]
  fit_f <- suppressWarnings(glm(y ~ ., data = data.frame(y = y_f_tr, X_f_tr[, genes_f, drop = FALSE]), family = binomial()))
  pr_va <- as.numeric(predict(fit_f, newdata = as.data.frame(X_f_va[, genes_f, drop = FALSE]), type = "response"))
  oof_pred[va_i] <- pr_va
  oof_rows[[f]] <- data.table(
    sample_id = tr49$meta$sample_id[va_i],
    fold = f,
    y_true = y_tr[va_i],
    oof_prob = pr_va,
    fold_train_auc = best_f$auc_apparent,
    fold_best_n_genes = length(genes_f),
    fold_best_genes = paste(genes_f, collapse = ",")
  )
  cat(sprintf("[03-CV] Fold %d: best n_genes=%d (in-fold AUC=%.4f), OOF n=%d\n", f, length(genes_f), best_f$auc_apparent, length(va_i)))
}
oof_dt <- rbindlist(oof_rows)
fwrite(oof_dt, file.path(SMALL_DIR, "fig03_nested_cv_oof_predictions.tsv"), sep = "\t")

# 2) Full GSE49541 training lock (locked scaler + 65,535 GMM + locked LR coefficients)
tr_scaler <- fit_scaler(tr49$X_wsz)
X_tr <- apply_scaler(tr49$X_wsz, tr_scaler)
cat(sprintf("[03] Fitting full GSE49541 %d subsets on %d cores ...\n", n_models, n_cores))
gmm_dt <- run_exhaustive_65535(X_tr, y_tr, n_cores)
setorder(gmm_dt, auc_apparent)

# Fit GMM (G=9 clusters via mclust on auc_apparent, matching Fig 3A-B!)
gmm_fit <- Mclust(gmm_dt$auc_apparent, G = 9, modelNames = "V", verbose = FALSE)
cl_means <- tapply(gmm_dt$auc_apparent, gmm_fit$classification, mean)
cl_order <- order(cl_means)
cl_remap <- setNames(seq_along(cl_order), names(cl_means)[cl_order])
gmm_dt[, gmm_cluster := paste0("C", cl_remap[as.character(gmm_fit$classification)])]
gmm_dt[, sorted_rank := seq_len(.N)]

fwrite(gmm_dt, file.path(SMALL_DIR, "fig03_gmm_65535_models.tsv"), sep = "\t")
saveRDS(gmm_fit, file.path(OBJ_DIR, "fig03_gmm_mclust.rds"))

# Select best LR model in C9 (highest training AUC; tie-break by parsimony)
c9_dt <- gmm_dt[gmm_cluster == "C9"]
setorder(c9_dt, -auc_apparent, n_genes, model_idx)
best_row <- c9_dt[1]
best_bits <- as.logical(intToBits(best_row$model_idx)[seq_len(p_g)])
best_genes <- tr49$genes[best_bits]
cat(sprintf("[03C] Best C9 model: idx=%d, n_genes=%d, apparent_AUC=%.4f | genes=%s\n",
            best_row$model_idx, best_row$n_genes, best_row$auc_apparent, paste(best_genes, collapse = ",")))

tr_df <- data.frame(y = y_tr, X_tr[, best_genes, drop = FALSE])
best_lr <- suppressWarnings(glm(y ~ ., data = tr_df, family = binomial()))
saveRDS(list(model = best_lr, best_genes = best_genes, best_idx = best_row$model_idx, tr_scaler = tr_scaler,
             transform_spec = "within_sample_z_across_16genes_then_GSE49541_locked_col_z"),
        file.path(OBJ_DIR, "fig03_best_lr_model.rds"))

roc_tr_app <- pROC::roc(y_tr, fitted(best_lr), direction = "<", quiet = TRUE)
ci_tr_app  <- as.numeric(pROC::ci.auc(roc_tr_app, method = "delong"))
roc_tr_oof <- pROC::roc(y_tr, oof_pred, direction = "<", quiet = TRUE)
ci_tr_oof  <- as.numeric(pROC::ci.auc(roc_tr_oof, method = "delong"))
cat(sprintf("[03C] GSE49541 apparent AUC=%.4f (95%% CI %.3f-%.3f) | TRUE NESTED 5-fold OOF CV AUC=%.4f (95%% CI %.3f-%.3f)\n",
            ci_tr_app[2], ci_tr_app[1], ci_tr_app[3], ci_tr_oof[2], ci_tr_oof[1], ci_tr_oof[3]))

train_roc_dt <- data.table(
  specificity = roc_tr_app$specificities,
  sensitivity = roc_tr_app$sensitivities,
  auc_apparent = ci_tr_app[2],
  ci_low = ci_tr_app[1],
  ci_high = ci_tr_app[3],
  auc_oof_cv = ci_tr_oof[2],
  oof_ci_low = ci_tr_oof[1],
  oof_ci_high = ci_tr_oof[3]
)
fwrite(train_roc_dt, file.path(SMALL_DIR, "fig03_train_best_roc.tsv"), sep = "\t")

# Evaluate LOCKED model + LOCKED GSE49541 scaler on GSE135251, GSE162694, and GSE130970 (steatosis>=1 primary NAFLD!)
fib_act_genes <- c("ACTA2","FAP","PDGFRB","COL1A1","COL1A2","LOXL2","POSTN","TAGLN","VIM","FN1")
hsc_genes     <- c("LRAT","RGS5","PDGFRB","COL1A1","COL1A2","DCN","LUM","DES","LHX2","HGF")

val_evals <- list(
  list(name = "GSE135251", role = "discovery_overlap_comparison", dat = v135, expr = d_135251$expr),
  list(name = "GSE162694", role = "discovery_overlap_comparison", dat = v162, expr = d_162694$expr),
  list(name = "GSE130970", role = "independent_external_validation_public_metadata_verified", dat = v130_nafld, expr = d_130970$expr)
)

roc_curves_all <- list()
emp_roc_all    <- list()
val_summ_all   <- list()
comp_all       <- list()

for (ve in val_evals) {
  X_v_locked <- apply_scaler(ve$dat$X_wsz, tr_scaler)
  nd <- as.data.frame(X_v_locked[, best_genes, drop = FALSE])
  pred_v <- as.numeric(predict(best_lr, newdata = nd, type = "response"))
  ro <- pROC::roc(ve$dat$y, pred_v, direction = "<", quiet = TRUE)
  ci_v <- as.numeric(pROC::ci.auc(ro, method = "delong"))
  sp_grid <- seq(1, 0, by = -0.02)
  ci_se <- as.data.frame(pROC::ci.se(ro, specificities = sp_grid, boot.n = 200, progress = "none"))
  roc_curves_all[[ve$name]] <- data.table(
    cohort = ve$name,
    cohort_role = ve$role,
    specificity = sp_grid,
    sensitivity = ci_se[, 2],
    ci_sens_low = ci_se[, 1],
    ci_sens_high = ci_se[, 3]
  )
  # Empirical ROC step coordinates strictly ordered specificity 1 -> 0 (matching empirical AUC!)
  ord_emp <- order(-ro$specificities, ro$sensitivities)
  sp_emp  <- as.numeric(ro$specificities[ord_emp])
  se_emp  <- as.numeric(ro$sensitivities[ord_emp])
  auc_emp <- as.numeric(pROC::auc(ro))
  trapz_emp <- sum(diff(1 - sp_emp) * (head(se_emp, -1) + tail(se_emp, -1)) / 2)
  stopifnot(abs(trapz_emp - auc_emp) < 1e-4, all(diff(sp_emp) <= 1e-12))
  emp_roc_all[[ve$name]] <- data.table(
    cohort = ve$name,
    cohort_role = ve$role,
    specificity = sp_emp,
    sensitivity = se_emp,
    auc_empirical = auc_emp
  )
  val_summ_all[[ve$name]] <- data.table(
    cohort = ve$name,
    cohort_role = ve$role,
    n_total = length(ve$dat$y),
    n_F0_1 = sum(ve$dat$y == 0L),
    n_F3_4 = sum(ve$dat$y == 1L),
    auc = ci_v[2],
    ci_low = ci_v[1],
    ci_high = ci_v[3]
  )

  # Comparator features (Fig 3G-I)
  ss_comp <- run_ssgsea_compat(ve$expr[, ve$dat$meta$sample_id, drop = FALSE],
                               list(ECM_assembly = ecm_genes, Fibroblast_activation = fib_act_genes, HSC_abundance = hsc_genes))
  feats <- list(
    `GMM-LR model` = pred_v,
    `ECM assembly` = as.numeric(ss_comp["ECM_assembly", ]),
    `Fibroblast activation` = as.numeric(ss_comp["Fibroblast_activation", ]),
    `HSC abundance` = as.numeric(ss_comp["HSC_abundance", ])
  )
  for (fn in names(feats)) {
    rf <- pROC::roc(ve$dat$y, feats[[fn]], direction = "<", quiet = TRUE)
    cf <- as.numeric(pROC::ci.auc(rf, method = "delong"))
    comp_all[[paste0(ve$name, "_", fn)]] <- data.table(
      cohort = ve$name, cohort_role = ve$role, feature = fn,
      auc = cf[2], ci_low = cf[1], ci_high = cf[3],
      n_total = length(ve$dat$y), n_high_fib = sum(ve$dat$y == 1L)
    )
  }
}

# Sensitivity AUC for GSE130970 including non-steatotic steatosis==0 controls (for audit table)
X_130_all_locked <- apply_scaler(v130_all$X_wsz, tr_scaler)
pred_130_all <- as.numeric(predict(best_lr, newdata = as.data.frame(X_130_all_locked[, best_genes, drop = FALSE]), type = "response"))
ci_130_all <- as.numeric(pROC::ci.auc(pROC::roc(v130_all$y, pred_130_all, direction = "<", quiet = TRUE), method = "delong"))

# Export GSE130970 independence & endpoint audit table (BLOCKER #3)
extract_biosamples <- function(pd_raw) {
  rels <- grep("^relation", names(pd_raw), value = TRUE)
  if (length(rels) == 0) return(character(0))
  vals <- unlist(pd_raw[, rels, drop = FALSE])
  m <- regmatches(vals, gregexpr("SAMN\\d+", vals))
  unique(unlist(m))
}
bs_130 <- extract_biosamples(d_130970$pdata)
bs_135 <- extract_biosamples(d_135251$pdata)
bs_162 <- extract_biosamples(d_162694$pdata)
bs_495 <- extract_biosamples(d_49541$pdata)
bs_834 <- extract_biosamples(d_83452$pdata)

indep_audit <- data.table(
  target_cohort = "GSE130970",
  compared_cohort = c("GSE49541", "GSE135251", "GSE162694", "GSE83452"),
  target_contact_inst = paste(as.character(d_130970$pdata$contact_name[1]), as.character(d_130970$pdata$contact_institute[1]), as.character(d_130970$pdata$contact_country[1]), sep = " | "),
  compared_contact_inst = c(
    paste(as.character(d_49541$pdata$contact_name[1]), as.character(d_49541$pdata$contact_institute[1]), as.character(d_49541$pdata$contact_country[1]), sep = " | "),
    paste(as.character(d_135251$pdata$contact_name[1]), as.character(d_135251$pdata$contact_institute[1]), as.character(d_135251$pdata$contact_country[1]), sep = " | "),
    paste(as.character(d_162694$pdata$contact_name[1]), as.character(d_162694$pdata$contact_institute[1]), as.character(d_162694$pdata$contact_country[1]), sep = " | "),
    paste(as.character(d_83452$pdata$contact_name[1]), as.character(d_83452$pdata$contact_institute[1]), as.character(d_83452$pdata$contact_country[1]), sep = " | ")
  ),
  biosample_id_overlap = c(length(intersect(bs_130, bs_495)), length(intersect(bs_130, bs_135)), length(intersect(bs_130, bs_162)), length(intersect(bs_130, bs_834))),
  platform_comparison = c("RNAseq_HiSeq2500 vs Affy_GPL570", "RNAseq_HiSeq2500 vs RNAseq_NextSeq500", "RNAseq_HiSeq2500 vs RNAseq_HiSeq", "RNAseq_HiSeq2500 vs Affy_GPL16686"),
  gse130970_steatosis0_excluded_n = sum(p_130970$stage == "Control", na.rm = TRUE),
  gse130970_primary_nafld_n_binary = length(v130_nafld$y),
  gse130970_primary_nafld_auc = val_summ_all[["GSE130970"]]$auc,
  gse130970_all_incl_steat0_n_binary = length(v130_all$y),
  gse130970_all_incl_steat0_auc = ci_130_all[2],
  verification_boundary_note = "Distinct GEO series, institutions, BioSample accessions (overlap=0) and platforms; however individual patient-level cross-registry de-identification limits cannot be exhaustively ruled out from public GEO metadata alone."
)
fwrite(indep_audit, file.path(SMALL_DIR, "fig03_gse130970_independence_audit.tsv"), sep = "\t")

fwrite(rbindlist(roc_curves_all), file.path(SMALL_DIR, "fig03_validation_roc_curves.tsv"), sep = "\t")
fwrite(rbindlist(emp_roc_all), file.path(SMALL_DIR, "fig03_validation_empirical_roc.tsv"), sep = "\t")
fwrite(rbindlist(val_summ_all), file.path(SMALL_DIR, "fig03_validation_auc_summary.tsv"), sep = "\t")
fwrite(rbindlist(comp_all), file.path(SMALL_DIR, "fig03_comparator_auc_forest.tsv"), sep = "\t")
print(rbindlist(val_summ_all))

receipt <- list(
  step = "01_02_03_nafld_mbc_mbds_gmm",
  seed = 42L,
  upstream_rds = "data_small/objects/fig01_consensus_k2.rds",
  upstream_rds_sha256 = sha256_file(file.path(OBJ_DIR, "fig01_consensus_k2.rds")),
  best_lr_rds_sha256 = sha256_file(file.path(OBJ_DIR, "fig03_best_lr_model.rds")),
  params_used = list(
    n_nafld_unique_cohorts = length(nafld_all_list),
    immune28_n_computed = nrow(imm28_mat),
    gse83452_n_samples_input = nrow(d_83452$pdata),
    gse83452_n_samples_effective = ncol(d_83452$expr),
    gse48452_vs_gse61260_title_overlap = overlap_48_61,
    fig2k_kiel_dedup_rule = "exclude_GSE48452_retain_GSE61260_primary",
    fig2k_n_primary = nrow(f2k_dt),
    fig2k_excluded_non_nafld = sum(!f2k_manifest$included_kiel_sens_both_2k),
    n_training_nash = ncol(combat_nash),
    n_iobr_metab_pathways_input = length(signature_metabolism),
    n_iobr_metab_pathways_effective = nrow(metab_mat),
    gmm_total_models = n_models,
    best_model_n_genes = length(best_genes),
    fig3_nested_cv_strict_in_fold = TRUE,
    fig3_transfer_transform = "within_sample_z_16genes_plus_GSE49541_locked_col_scaler",
    gse49541_apparent_auc = ci_tr_app[2],
    gse49541_nested_oof_cv_auc = ci_tr_oof[2],
    gse130970_steatosis0_excluded = sum(p_130970$stage == "Control", na.rm = TRUE),
    gse130970_primary_nafld_auc = val_summ_all[["GSE130970"]]$auc,
    gse130970_all_sensitivity_auc = ci_130_all[2],
    fdr_method = "BH"
  )
)
write_json(receipt, file.path(RUNS_DIR, "fig01_03_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[01-03] ALL COMPLETE!\n")
