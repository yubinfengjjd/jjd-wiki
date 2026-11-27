## ============================================================================
## pmc13788201 · Step 02 — STARTRAC-dist Ro/e, scDist condition distances,
## native 6-method MSigDB Hallmark scoring + RobustRankAggreg (no irGSEA).
## npj Precis Oncol (2026) 10:452 — Methods pp. 14-15.
##
## All composition statistics (Ro/e contingency, scDist, donor summaries) are
## computed on the FULL UNBIASED QC object saved by step 01. Cell-level
## Hallmark scoring runs on the frozen stratified display subset (max 2500
## cells, tissue_group x celltype, seed 42, zero marker conditioning) — allowed
## by plan §2.1 for compute-heavy modules; every (tissue_group, celltype)
## stratum is recorded in the receipt.
##
## scDist design: fixed effect = tissue_group restricted to the binary
## Tumor(LN+) vs Tumor(LN-) contrast (reference = Tumor(LN-)); random effect
## = patient_id. Because LN+ has exactly one donor (Patient 02), the random
## effect is collinear with the condition — detected programmatically and run
## anyway per Methods (paper used the same design); a random-effects-free
## sensitivity run is always executed and both models are exported + logged.
##
## 6 scoring methods: AUCell, UCell, singscore, ssGSEA (GSVA 2.x
## GSVA::ssgseaParam API), z-score, Seurat::AddModuleScore. Per
## (tissue_group, celltype) cells are ranked vs rest within the same tissue
## group (Wilcoxon AUC + p, BH-FDR per family), then the 6 ranked lists are
## aggregated with RobustRankAggreg::aggregateRanks (RRA < 0.05 significant).
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(Seurat)
  library(SeuratObject)
  library(Matrix)
  library(data.table)
  library(jsonlite)
})

T0 <- Sys.time()
SEED <- 42L

.resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root)) return(normalizePath(env_root, winslash = "/", mustWork = FALSE))
  fa <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(fa) > 0L) return(normalizePath(file.path(dirname(sub("^--file=", "", fa[1])), ".."), winslash = "/", mustWork = FALSE))
  normalizePath(".", winslash = "/", mustWork = FALSE)
}
PROJ <- .resolve_paper_root()
DS   <- file.path(PROJ, "data_small")
FIG1 <- file.path(DS, "fig01")
RUNS <- file.path(PROJ, "runs")
dir.create(FIG1, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS, recursive = TRUE, showWarnings = FALSE)

TGROUP_ORDER <- c("ANT", "Tumor(LN-)", "Tumor(LN+)")
CT_ORDER <- c("T cell", "NK cell", "B cell", "Plasma",
              "Throcytes", "Myeloid", "Fib", "Endo")
METHOD_ORDER <- c("AUCell", "UCell", "singscore", "ssGSEA",
                  "zscore", "AddModuleScore")
MIN_CELLS_GROUP <- 5L

write_tsv <- function(x, path) {
  data.table::fwrite(as.data.frame(x), path, sep = "\t", quote = FALSE)
  message("  wrote ", basename(path), " (", nrow(x), " rows)")
}

## ============================================================================
## 0. Load FULL UNBIASED QC object
## ============================================================================
message("== Step 02: load full QC object ==")

obj <- readRDS(file.path(DS, "step01_scrna_full_qc.rds"))
obj <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(obj),
                                 error = function(e) obj))
stopifnot(all(c("celltype", "tissue_group", "patient_id",
                "sample_id") %in% names(obj@meta.data)))
obj$celltype <- factor(as.character(obj$celltype), levels = CT_ORDER)
meta <- obj@meta.data
meta$cell <- rownames(meta)

## ============================================================================
## 1. STARTRAC-dist Ro/e — celltype x tissue_group on FULL QC
## ============================================================================
message("== Step 02: Ro/e ==")

obs <- table(celltype = meta$celltype, tissue_group = meta$tissue_group)
keep_r <- rowSums(obs) > 0
keep_c <- colSums(obs) > 0
obs_use <- obs[keep_r, keep_c, drop = FALSE]
chi <- suppressWarnings(chisq.test(obs_use))
roe_full <- matrix(NA_real_, nrow = nrow(obs), ncol = ncol(obs),
                   dimnames = dimnames(obs))
exp_full <- roe_full
roe_full[keep_r, keep_c] <- obs_use / chi$expected
exp_full[keep_r, keep_c] <- chi$expected
exp_ct <- exp_full
roe <- roe_full

roe_symbol <- function(x) {
  ifelse(is.na(x), NA_character_,
         ifelse(x == 0, "-",
                ifelse(x < 0.2, "+/-",
                       ifelse(x < 0.8, "+",
                              ifelse(x < 1, "++",
                                     ifelse(x < 1.5, "+++", "++++"))))))
}

roe_tab <- do.call(rbind, lapply(rownames(obs), function(ct) {
  do.call(rbind, lapply(colnames(obs), function(tg) {
    data.frame(
      celltype = ct,
      tissue_group = tg,
      observed = unname(obs[ct, tg]),
      expected = round(unname(exp_ct[ct, tg]), 4),
      roe = round(unname(roe[ct, tg]), 4),
      roe_symbol = roe_symbol(unname(roe[ct, tg])),
      chi2_stat = unname(chi$statistic),
      chi2_df = unname(chi$parameter),
      chi2_p = chi$p.value,
      note = "descriptive replication; LN+ = single donor (Patient 02)",
      stringsAsFactors = FALSE
    )
  }))
}))
write_tsv(roe_tab, file.path(FIG1, "fig01_roe.tsv"))

## ============================================================================
## 2. scDist — Tumor(LN+) vs Tumor(LN-) across the 8 cell types (FULL QC)
## ============================================================================
message("== Step 02: scDist ==")

tcells <- meta$cell[meta$tissue_group %in% c("Tumor(LN-)", "Tumor(LN+)")]
ld <- LayerData(obj, assay = "RNA", layer = "data")
mat_t <- ld[, tcells, drop = FALSE]
rm(ld)
gc(verbose = FALSE)

meta_t <- meta[tcells, , drop = FALSE]
meta_t$tissue_group <- factor(as.character(meta_t$tissue_group),
                              levels = c("Tumor(LN-)", "Tumor(LN+)"))
meta_t$patient_id <- factor(as.character(meta_t$patient_id))
meta_t$sample_id <- factor(as.character(meta_t$sample_id))
meta_t$celltype <- factor(as.character(meta_t$celltype), levels = CT_ORDER)

donors_per_group <- tapply(as.character(meta_t$patient_id),
                           meta_t$tissue_group,
                           function(x) length(unique(x)))
lnp_single_donor <- any(donors_per_group < 2)
ps_tab <- table(meta_t$patient_id, meta_t$sample_id)
sample_patient_equiv <- all(rowSums(ps_tab > 0) == 1) &&
  all(colSums(ps_tab > 0) == 1)
n_cells_scdist <- length(tcells)
n_genes_scdist <- nrow(mat_t)
scdist_note <- if (lnp_single_donor) {
  paste0("LN+ has n=1 donor (Patient 02): patient_id/sample_id random ",
         "effect collinear with tissue_group in the tumor subset; ",
         "primary run kept per Methods, random-effects-free sensitivity ",
         "run also executed")
} else {
  "all groups have >= 2 donors"
}
message("  scDist note: ", scdist_note)

run_scdist <- function(re) {
  tryCatch(
    scDist::scDist(normalized_counts = mat_t,
                   meta.data = meta_t,
                   fixed.effects = "tissue_group",
                   random.effects = re,
                   clusters = "celltype",
                   d = 20),
    error = function(e) e
  )
}

scd_primary <- run_scdist("patient_id")
primary_ok <- !inherits(scd_primary, "error") &&
  is.data.frame(scd_primary$results) && nrow(scd_primary$results) > 0
primary_re_label <- "patient_id"
if (!primary_ok) {
  message("  scDist with random.effects='patient_id' failed: ",
          if (inherits(scd_primary, "error"))
            conditionMessage(scd_primary) else "empty results",
          " -> falling back to random.effects='sample_id'")
  scd_primary <- run_scdist("sample_id")
  primary_re_label <- "sample_id"
  primary_ok <- !inherits(scd_primary, "error") &&
    is.data.frame(scd_primary$results) && nrow(scd_primary$results) > 0
}
if (!primary_ok) {
  message("  scDist with random.effects='sample_id' failed too ",
          "-> falling back to random.effects=NULL")
  scd_primary <- run_scdist(character(0))
  primary_re_label <- "none"
  primary_ok <- !inherits(scd_primary, "error") &&
    is.data.frame(scd_primary$results) && nrow(scd_primary$results) > 0
}

scd_null <- run_scdist(character(0))
null_ok <- !inherits(scd_null, "error") &&
  is.data.frame(scd_null$results) && nrow(scd_null$results) > 0

scd_rows <- list()
if (primary_ok) {
  r <- scd_primary$results
  scd_rows[["primary"]] <- data.frame(
    celltype = rownames(r),
    model = paste0("fixed=tissue_group; random=", primary_re_label),
    is_primary = TRUE,
    dist = r[["Dist."]],
    ci_low = r[["95% CI (low)"]],
    ci_high = r[["95% CI (upper)"]],
    p_val = r[["p.val"]],
    stringsAsFactors = FALSE)
}
if (null_ok) {
  r <- scd_null$results
  scd_rows[["sensitivity"]] <- data.frame(
    celltype = rownames(r),
    model = "fixed=tissue_group; random=none",
    is_primary = FALSE,
    dist = r[["Dist."]],
    ci_low = r[["95% CI (low)"]],
    ci_high = r[["95% CI (upper)"]],
    p_val = r[["p.val"]],
    stringsAsFactors = FALSE)
}
if (length(scd_rows) == 0) {
  scd_summary <- data.frame(
    celltype = character(0), model = character(0), is_primary = logical(0),
    dist = numeric(0), ci_low = numeric(0), ci_high = numeric(0),
    p_val = numeric(0), n_cells = integer(0), padj_BH = numeric(0),
    design_note = character(0), stringsAsFactors = FALSE)
  message("  WARNING: all scDist models failed; summary table is empty")
} else {
  scd_summary <- do.call(rbind, scd_rows)
  n_cells_ct <- table(meta_t$celltype)
  scd_summary$n_cells <- unname(n_cells_ct[scd_summary$celltype])
  scd_summary$padj_BH <- NA_real_
  for (mm in unique(scd_summary$model)) {
    ix <- which(scd_summary$model == mm)
    scd_summary$padj_BH[ix] <- p.adjust(scd_summary$p_val[ix], method = "BH")
  }
  scd_summary$design_note <- scdist_note
}
write_tsv(scd_summary, file.path(FIG1, "fig01_scdist_summary.tsv"))

## Fig. 1H — top 20 contributing genes for Myeloid (10 up + 10 down)
myeloid_genes <- data.frame()
if (primary_ok && "Myeloid" %in% names(scd_primary$vals) &&
    !is.null(scd_primary$vals[["Myeloid"]]$beta.hat)) {
  bh <- as.numeric(scd_primary$vals[["Myeloid"]]$beta.hat)
  gn <- scd_primary$gene.names
  df <- data.frame(gene = gn, condition_difference_score = bh,
                   stringsAsFactors = FALSE)
  up <- df[order(-df$condition_difference_score), ][seq_len(min(10, nrow(df))), ]
  up$direction <- "higher_in_Tumor(LN+)"
  dn <- df[order(df$condition_difference_score), ][seq_len(min(10, nrow(df))), ]
  dn$direction <- "lower_in_Tumor(LN+)__higher_in_Tumor(LN-)"
  myeloid_genes <- rbind(up, dn)
  myeloid_genes$reference <- "Tumor(LN-)"
  myeloid_genes$model <- paste0("fixed=tissue_group; random=",
                                primary_re_label)
} else {
  message("  WARNING: Myeloid cluster not present in scDist vals; ",
          "fig01_scdist_myeloid_genes.tsv will be empty")
  myeloid_genes <- data.frame(
    gene = character(0), condition_difference_score = numeric(0),
    direction = character(0), reference = character(0),
    model = character(0))
}
write_tsv(myeloid_genes, file.path(FIG1, "fig01_scdist_myeloid_genes.tsv"))
rm(mat_t)
gc(verbose = FALSE)

## ============================================================================
## 3. MSigDB Hallmark gene sets (50)
## ============================================================================
message("== Step 02: MSigDB Hallmark ==")

hm <- tryCatch(
  msigdbr::msigdbr(species = "Homo sapiens", collection = "H"),
  error = function(e1) tryCatch(
    msigdbr::msigdbr(db_species = "HS", collection = "H"),
    error = function(e2) msigdbr::msigdbr(species = "Homo sapiens",
                                          category = "H")))
gcol <- if ("gene_symbol" %in% names(hm)) "gene_symbol" else "human_gene_symbol"
hm_sets <- split(hm[[gcol]], hm$gs_name)
hm_sets <- lapply(hm_sets, unique)
message("  Hallmark sets fetched: ", length(hm_sets))

## ============================================================================
## 4. 6-method scoring on the frozen stratified display subset
## ============================================================================
message("== Step 02: load display subset + score ==")

sub_path <- file.path(DS, "step01_scrna_display_2500.rds")
if (file.exists(sub_path)) {
  sub <- readRDS(sub_path)
  scored_source <- "data_small/step01_scrna_display_2500.rds"
} else {
  message("  display subset missing; scoring falls back to FULL QC object")
  sub <- obj
  scored_source <- "data_small/step01_scrna_full_qc.rds (fallback)"
}
sub <- suppressWarnings(tryCatch(SeuratObject::JoinLayers(sub),
                                 error = function(e) sub))
sub$celltype <- factor(as.character(sub$celltype), levels = CT_ORDER)
sub$tissue_group <- factor(as.character(sub$tissue_group),
                           levels = TGROUP_ORDER)

hm_present <- lapply(hm_sets, function(s) intersect(s, rownames(sub)))
hm_empty <- names(hm_sets)[lengths(hm_present) == 0]
if (length(hm_empty) > 0) {
  message("  dropping ", length(hm_empty),
          " Hallmark sets with 0 mapped genes: ",
          paste(hm_empty, collapse = ", "))
}
hm_sets <- hm_sets[lengths(hm_present) > 0]
hm_present <- hm_present[names(hm_sets)]
hm_mapped <- lengths(hm_present)
hm_union <- unique(unlist(hm_present))

dat_sub <- LayerData(sub, assay = "RNA", layer = "data")
expr_dense <- as.matrix(dat_sub)               # genes x cells (display n)
score_cells <- colnames(sub)
S <- list()

## -- AUCell -----------------------------------------------------------------
message("  scoring: AUCell")
rk <- AUCell::AUCell_buildRankings(dat_sub, plotStats = FALSE,
                                   verbose = FALSE)
au <- AUCell::AUCell_calcAUC(hm_present, rk, verbose = FALSE)
S[["AUCell"]] <- t(AUCell::getAUC(au))
rm(rk, au)
gc(verbose = FALSE)

## -- UCell ------------------------------------------------------------------
message("  scoring: UCell")
U <- UCell::ScoreSignatures_UCell(matrix = dat_sub, features = hm_present)
colnames(U) <- sub("_UCell$", "", colnames(U))
S[["UCell"]] <- U[, intersect(names(hm_sets), colnames(U)), drop = FALSE]
rm(U)

## -- singscore ---------------------------------------------------------------
message("  scoring: singscore")
rkd <- singscore::rankGenes(expr_dense)
S[["singscore"]] <- do.call(cbind, lapply(names(hm_sets), function(nm) {
  singscore::simpleScore(rkd, upSet = hm_present[[nm]])$TotalScore
}))
colnames(S[["singscore"]]) <- names(hm_sets)
rm(rkd)
gc(verbose = FALSE)

## -- ssGSEA (GSVA 2.x ssgseaParam API; NOT deprecated method="ssgsea") --------
message("  scoring: ssGSEA")
par_ss <- GSVA::ssgseaParam(exprData = expr_dense, geneSets = hm_present)
g_ss <- GSVA::gsva(par_ss, verbose = FALSE)
S[["ssGSEA"]] <- t(as.matrix(g_ss))
rm(par_ss, g_ss)
gc(verbose = FALSE)

## -- z-score -----------------------------------------------------------------
message("  scoring: z-score")
zu <- expr_dense[hm_union, , drop = FALSE]
zm <- rowMeans(zu)
zsd <- sqrt(pmax(rowMeans(zu * zu) - zm^2, 0))
zsd[zsd == 0] <- NA_real_
zs <- (zu - zm) / zsd
S[["zscore"]] <- do.call(cbind, lapply(names(hm_sets), function(nm) {
  gs <- intersect(hm_present[[nm]], rownames(zs))
  colMeans(zs[gs, , drop = FALSE], na.rm = TRUE)
}))
colnames(S[["zscore"]]) <- names(hm_sets)
rm(zu, zm, zsd, zs)
gc(verbose = FALSE)

## -- Seurat::AddModuleScore --------------------------------------------------
message("  scoring: AddModuleScore")
sub <- Seurat::AddModuleScore(sub, features = hm_present, name = "HMS_")
S[["AddModuleScore"]] <- as.matrix(
  sub@meta.data[, paste0("HMS_", seq_along(hm_sets)), drop = FALSE])
colnames(S[["AddModuleScore"]]) <- names(hm_sets)
sub@meta.data[, paste0("HMS_", seq_along(hm_sets))] <- NULL

## harmonise orientation: all cells x 50, rows aligned to score_cells
S <- lapply(METHOD_ORDER, function(mn) {
  m <- S[[mn]]
  if (!is.null(rownames(m)) && !identical(rownames(m), score_cells) &&
      all(score_cells %in% rownames(m))) {
    m <- m[score_cells, , drop = FALSE]
  }
  if (nrow(m) != length(score_cells) &&
      ncol(m) == length(score_cells)) m <- t(m)
  mm2 <- matrix(NA_real_, nrow = length(score_cells),
                ncol = length(hm_sets),
                dimnames = list(score_cells, names(hm_sets)))
  cn <- intersect(names(hm_sets), colnames(m))
  mm2[, cn] <- as.matrix(m[, cn, drop = FALSE])
  mm2
})
names(S) <- METHOD_ORDER

score_finite_audit <- lapply(S, function(m) {
  list(n_na = sum(is.na(m)), n_inf = sum(is.infinite(m)),
       range = if (all(is.finite(m))) range(m) else NULL)
})

## ============================================================================
## 5. Per (tissue_group, celltype): Wilcoxon vs rest + BH-FDR + RRA
## ============================================================================
message("== Step 02: per-group ranks + RRA ==")

meta_s <- sub@meta.data
groups <- intersect(TGROUP_ORDER, unique(as.character(meta_s$tissue_group)))
ctypes <- intersect(CT_ORDER, unique(as.character(meta_s$celltype)))

rra_all <- list()
skipped_groups <- list()

for (g in groups) {
  for (ct in ctypes) {
    in_m <- meta_s$tissue_group == g & meta_s$celltype == ct
    out_m <- meta_s$tissue_group == g & meta_s$celltype != ct
    n_in <- sum(in_m); n_out <- sum(out_m)
    key <- paste(g, ct, sep = "||")

    if (n_in < MIN_CELLS_GROUP || n_out < MIN_CELLS_GROUP) {
      skipped_groups[[key]] <- list(tissue_group = g, celltype = ct,
                                    n_in = n_in, n_out = n_out,
                                    reason = "fewer than 5 scored cells")
      tmpl <- data.frame(
        tissue_group = g, celltype = ct, pathway = names(hm_sets),
        n_cells_in = n_in, n_cells_out = n_out,
        stringsAsFactors = FALSE)
      for (mn in METHOD_ORDER) {
        tmpl[[paste0("rank_", mn)]] <- NA_real_
        tmpl[[paste0("auc_", mn)]] <- NA_real_
        tmpl[[paste0("padj_", mn)]] <- NA_real_
      }
      tmpl$rra_score <- NA_real_
      tmpl$rra_significant <- FALSE
      tmpl$n_methods <- 0L
      tmpl$note <- "insufficient scored cells; group skipped"
      rra_all[[key]] <- tmpl
      next
    }

    rank_lists <- list()
    per_method <- list()
    for (mn in METHOD_ORDER) {
      m <- S[[mn]]
      p <- auc <- rep(NA_real_, length(hm_sets))
      for (j in seq_along(hm_sets)) {
        x <- m[in_m, j]; y <- m[out_m, j]
        w <- suppressWarnings(
          wilcox.test(x, y, exact = FALSE)$p.value)
        p[j] <- ifelse(is.finite(w), w, 1)
        nx <- length(x)
        r <- rank(c(x, y), ties.method = "average")
        auc[j] <- (sum(r[seq_len(nx)]) - nx * (nx + 1) / 2) /
          (nx * length(y))
      }
      padj <- p.adjust(p, method = "BH")
      auc_o <- ifelse(is.finite(auc), auc, 0.5)
      ord <- order(-auc_o, p, names(hm_sets))
      rk <- match(seq_along(hm_sets), ord)
      rank_lists[[mn]] <- names(hm_sets)[ord]
      per_method[[mn]] <- list(p = p, padj = padj, auc = auc, rank = rk)
    }

    rra <- RobustRankAggreg::aggregateRanks(rank_lists)
    sc_col <- setdiff(names(rra), c("Name", "name"))[1]
    rra_df <- data.frame(pathway = rra$Name, rra_score = rra[[sc_col]],
                         stringsAsFactors = FALSE)

    blk <- rra_df
    blk$tissue_group <- g
    blk$celltype <- ct
    blk$n_cells_in <- n_in
    blk$n_cells_out <- n_out
    blk$rra_significant <- blk$rra_score < 0.05
    blk$n_methods <- length(rank_lists)
    blk$note <- ""
    for (mn in METHOD_ORDER) {
      pm <- per_method[[mn]]
      blk[[paste0("rank_", mn)]] <- pm$rank[
        match(blk$pathway, names(hm_sets))]
      blk[[paste0("auc_", mn)]] <- pm$auc[
        match(blk$pathway, names(hm_sets))]
      blk[[paste0("padj_", mn)]] <- pm$padj[
        match(blk$pathway, names(hm_sets))]
    }
    rra_all[[key]] <- blk[, c("tissue_group", "celltype", "pathway",
                              "n_cells_in", "n_cells_out",
                              paste0("rank_", METHOD_ORDER),
                              paste0("auc_", METHOD_ORDER),
                              paste0("padj_", METHOD_ORDER),
                              "rra_score", "rra_significant",
                              "n_methods", "note")]
  }
}
rra_all_df <- do.call(rbind, rra_all)
rownames(rra_all_df) <- NULL
write_tsv(rra_all_df, file.path(FIG1, "fig01_rra_hallmark_all.tsv"))

## ---- UpSet-ready tables (Fig. 1I/J, SFig. 1B) -------------------------------
upset_for <- function(g, path) {
  sig <- rra_all_df[rra_all_df$tissue_group == g &
                      !is.na(rra_all_df$rra_significant) &
                      rra_all_df$rra_significant, , drop = FALSE]
  if (nrow(sig) == 0) {
    out <- data.frame(
      pathway = character(0), celltype = character(0),
      rra_score = numeric(0), n_celltypes_significant = integer(0),
      celltype_set = character(0), min_rra = numeric(0),
      mean_rra = numeric(0), stringsAsFactors = FALSE)
  } else {
    sets_by_pw <- tapply(sig$celltype, sig$pathway,
                         function(x) paste(sort(x), collapse = ";"))
    n_by_pw <- tapply(sig$celltype, sig$pathway, length)
    min_by_pw <- tapply(sig$rra_score, sig$pathway, min)
    mean_by_pw <- tapply(sig$rra_score, sig$pathway, mean)
    out <- sig[, c("pathway", "celltype", "rra_score")]
    out$n_celltypes_significant <- unname(n_by_pw[out$pathway])
    out$celltype_set <- unname(sets_by_pw[out$pathway])
    out$min_rra <- unname(min_by_pw[out$pathway])
    out$mean_rra <- unname(mean_by_pw[out$pathway])
    out <- out[order(-out$n_celltypes_significant, out$rra_score), ]
  }
  write_tsv(out, path)
}
upset_for("Tumor(LN-)", file.path(FIG1, "fig01_rra_upset_ln_neg.tsv"))
upset_for("Tumor(LN+)", file.path(FIG1, "fig01_rra_upset_ln_pos.tsv"))
upset_for("ANT",        file.path(FIG1, "sfig01_rra_upset_ant.tsv"))

## ---- Bubble-ready tables (SFig. 1C/D) ---------------------------------------
bubble_for <- function(g, path) {
  out <- rra_all_df[rra_all_df$tissue_group == g,
                    c("tissue_group", "celltype", "pathway",
                      "rra_score", "rra_significant", "n_methods",
                      "n_cells_in")]
  out <- out[order(out$celltype, out$rra_score), ]
  write_tsv(out, path)
}
bubble_for("Tumor(LN-)", file.path(FIG1, "sfig01_rra_bubble_ln_neg.tsv"))
bubble_for("Tumor(LN+)", file.path(FIG1, "sfig01_rra_bubble_ln_pos.tsv"))

## ============================================================================
## 6. Donor-level support + paired Tumor-ANT summary (BLOCKER 3 compliance)
## ============================================================================
message("== Step 02: donor-level summary ==")

donor_tab <- aggregate(cell ~ patient_id + paired_group + tissue_group +
                         ln_status + celltype, data = meta, FUN = length)
names(donor_tab)[ncol(donor_tab)] <- "n_cells_fullqc"
grp_tot <- aggregate(n_cells_fullqc ~ patient_id + tissue_group,
                     donor_tab, sum)
names(grp_tot)[3] <- "group_total_fullqc"
donor_tab <- merge(donor_tab, grp_tot, by = c("patient_id", "tissue_group"))
donor_tab$prop_within_patient_group <-
  donor_tab$n_cells_fullqc / donor_tab$group_total_fullqc

## pathway medians of UCell scores over the scored display cells
meta_s$pt_ct <- paste(as.character(meta_s$patient_id),
                      as.character(meta_s$tissue_group),
                      as.character(meta_s$celltype), sep = "||")
u_mat <- S[["UCell"]]
rownames(u_mat) <- score_cells
med_list <- lapply(seq_len(nrow(donor_tab)), function(i) {
  k <- paste(as.character(donor_tab$patient_id[i]),
             as.character(donor_tab$tissue_group[i]),
             as.character(donor_tab$celltype[i]), sep = "||")
  cells_i <- score_cells[meta_s$pt_ct == k]
  n_scored <- length(cells_i)
  if (n_scored == 0) {
    return(c(n_scored = 0L, stats::setNames(rep(NA_real_, length(hm_sets)),
                                            names(hm_sets))))
  }
  c(n_scored = n_scored,
    apply(u_mat[cells_i, , drop = FALSE], 2, median, na.rm = TRUE))
})
med_df <- as.data.frame(do.call(rbind, med_list), check.names = FALSE)
names(med_df) <- c("n_cells_scored",
                   paste0("med_ucell_", names(hm_sets)))
donor_tab <- cbind(donor_tab, med_df)
donor_tab$note <- paste0(
  "cell-level stats descriptive replication only; LN+ tissue is a single ",
  "donor (Patient 02) so LN status is collinear with donor; pathway ",
  "medians computed on stratified display subset (n=2500, seed 42)")
write_tsv(donor_tab, file.path(FIG1, "step02_donor_level_summary.tsv"))

## ============================================================================
## 7. Receipt
## ============================================================================
message("== Step 02: receipt ==")

n_sig <- tapply(rra_all_df$rra_significant, rra_all_df$tissue_group,
                sum, na.rm = TRUE)

receipt <- list(
  step = "02_roe_scdist_rra",
  generated_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
  seed = SEED,
  r_version = R.version.string,
  package_versions = list(
    scDist = as.character(packageVersion("scDist")),
    msigdbr = as.character(packageVersion("msigdbr")),
    AUCell = as.character(packageVersion("AUCell")),
    UCell = as.character(packageVersion("UCell")),
    singscore = as.character(packageVersion("singscore")),
    GSVA = as.character(packageVersion("GSVA")),
    RobustRankAggreg = as.character(packageVersion("RobustRankAggreg")),
    lme4 = as.character(packageVersion("lme4"))
  ),
  roe = list(
    table = "celltype x tissue_group on FULL QC",
    chi2_stat = unname(chi$statistic),
    chi2_df = unname(chi$parameter),
    chi2_p = chi$p.value,
    symbol_tiers = paste0("- [0]; +/- (0,0.2); + [0.2,0.8); ++ [0.8,1); ",
                          "+++ [1,1.5); ++++ [>=1.5]")
  ),
  scdist = list(
    contrast = "Tumor(LN+) vs Tumor(LN-), reference = Tumor(LN-)",
    n_cells = n_cells_scdist,
    n_genes = n_genes_scdist,
    donors_per_group = as.list(donors_per_group),
    lnp_single_donor_collinear = lnp_single_donor,
    sample_id_equals_patient_id_in_subset = sample_patient_equiv,
    primary_random_effect = primary_re_label,
    primary_completed = primary_ok,
    sensitivity_model_random_none_completed = null_ok,
    design_note = scdist_note,
    clusters_evaluated = if (primary_ok) rownames(scd_primary$results)
      else character(0),
    clusters_skipped = if (primary_ok)
      setdiff(levels(meta_t$celltype), rownames(scd_primary$results))
      else CT_ORDER,
    d_pcs = 20,
    min_count_per_cell = 20
  ),
  hallmark_rra = list(
    n_gene_sets = length(hm_sets),
    n_sets_dropped_zero_mapped = length(hm_empty),
    sets_dropped = hm_empty,
    gene_set_source = "msigdbr Homo sapiens collection=H",
    genes_mapped_per_set = as.list(hm_mapped),
    scored_on = scored_source,
    n_cells_scored = length(score_cells),
    methods = METHOD_ORDER,
    comparison = "cells of (tissue_group, celltype) vs rest within same tissue_group",
    rank_statistic = "Wilcoxon AUC desc, ties by p then name",
    fdr_family = "BH per (tissue_group x celltype x method) over 50 pathways",
    rra = "RobustRankAggreg::aggregateRanks over 6 ranked lists, RRA<0.05",
    n_significant_per_group = as.list(n_sig),
    skipped_groups = skipped_groups,
    score_matrix_audit = score_finite_audit
  ),
  outputs = list(
    roe = "data_small/fig01/fig01_roe.tsv",
    scdist_summary = "data_small/fig01/fig01_scdist_summary.tsv",
    scdist_myeloid = "data_small/fig01/fig01_scdist_myeloid_genes.tsv",
    rra_all = "data_small/fig01/fig01_rra_hallmark_all.tsv",
    upset = c("data_small/fig01/fig01_rra_upset_ln_neg.tsv",
              "data_small/fig01/fig01_rra_upset_ln_pos.tsv",
              "data_small/fig01/sfig01_rra_upset_ant.tsv"),
    bubble = c("data_small/fig01/sfig01_rra_bubble_ln_neg.tsv",
               "data_small/fig01/sfig01_rra_bubble_ln_pos.tsv"),
    donor_summary = "data_small/fig01/step02_donor_level_summary.tsv"
  ),
  runtime_seconds = as.numeric(difftime(Sys.time(), T0, units = "secs"))
)
jsonlite::write_json(receipt, file.path(RUNS, "step02_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE, digits = NA)

message("== Step 02 done ==")
