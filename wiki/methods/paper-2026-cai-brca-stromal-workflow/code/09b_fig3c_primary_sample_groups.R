# ============================================================
# Stage 5 -> Stage 6 Supplement: Persist Fig 3C per-sample primary groups
#   from 8-checkpoint-gene-excluded BayesPrism on frozen 01A TCGA (n=1,081)
#   Outputs ONLY:
#     - data_small/tables/fig3c_primary_sample_groups.tsv
#     - data_small/tables/fig3c_checkpoint_primary.tsv (synced from same theta_no_cp)
#     - runs/fig3c_primary_group_receipt.json (independent 8/8 Wilcoxon P & BH Q audit)
#   Does NOT modify Cox, Fig 3A, 51-slice RCTD, CellChat, CellPhoneDB, or any other object.
# Seed: 42 | n.cores = 4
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
  library(Matrix)
  library(data.table)
  library(jsonlite)
  library(BayesPrism)
})

TAB_DIR <- file.path(PAPER_ROOT, "data_small", "tables")
OBJ_DIR <- file.path(PAPER_ROOT, "data_small", "objects")
RUN_DIR <- file.path(PAPER_ROOT, "runs")

TCGA_COUNTS <- file.path(OBJ_DIR, "tcga_brca_full_raw_counts.rds")
TCGA_CLIN   <- file.path(TAB_DIR, "tcga_brca_clinical_clean.tsv")
REF_RDS     <- file.path(OBJ_DIR, "bayesprism_sc_reference.rds")

ANCHOR <- "C10_lpFib_ABCA8"
CHECKPOINT8 <- c("PDCD1", "CTLA4", "HAVCR2", "CD274", "ICOS", "TNFRSF4", "TIGIT", "CD276")

# 1) Load frozen 01A TCGA reconstructed integer counts & scRNA reference
counts_sp <- readRDS(TCGA_COUNTS)
stopifnot(ncol(counts_sp) == 1081L, max(abs(counts_sp@x - round(counts_sp@x))) < 1e-6)
clin <- fread(TCGA_CLIN)
clin <- clin[match(colnames(counts_sp), clin$sample), ]
stopifnot(all(clin$sample == colnames(counts_sp)))

ref <- readRDS(REF_RDS)
ref_counts <- ref$counts
ref_ct <- as.character(ref$celltypes)
names(ref_ct) <- colnames(ref_counts)
stopifnot(ANCHOR %in% ref_ct)

genes_common <- intersect(rownames(counts_sp), rownames(ref_counts))
lib <- Matrix::colSums(counts_sp)
m_dense <- as.matrix(counts_sp[genes_common, , drop = FALSE])
expr_log2cpm1   <- log2(t(t(m_dense) / pmax(lib[colnames(m_dense)], 1) * 1e6) + 1)
expr_log2count1 <- log2(m_dense[CHECKPOINT8, , drop = FALSE] + 1)
rm(m_dense); invisible(gc(verbose = FALSE))

# 2) Identical feature selection as src/09_bulk_bayesprism_cox.R -> exclude all 8 checkpoint genes
sc_for_clean <- ref_counts[genes_common, , drop = FALSE]
clean_ok <- tryCatch({
  sc_t <- as.matrix(t(sc_for_clean))
  cl <- BayesPrism::cleanup.genes(input = sc_t, input.type = "count.matrix",
        species = "hs", gene.group = c("Rb", "Mrp", "other_Rb", "chrM", "MALAT1"),
        exp.cells = 5)
  rm(sc_t); colnames(cl)
}, error = function(e) e)
clean_genes <- if (inherits(clean_ok, "error")) {
  genes_common[!grepl("^MT-|^RP[SL]|^RPLP|^RPSA|^MALAT1", genes_common)]
} else clean_ok

sc_cl <- ref_counts[clean_genes, , drop = FALSE]
types <- sort(unique(ref_ct))
mean_in <- sapply(types, function(ct) Matrix::rowSums(sc_cl[, ref_ct == ct, drop = FALSE]) / sum(ref_ct == ct))
colnames(mean_in) <- types
srt <- apply(mean_in, 1, function(r) sort(r, decreasing = TRUE)[1:2])
score <- log2((srt[1, ] + 1) / (srt[2, ] + 1))
top_type <- colnames(mean_in)[apply(mean_in, 1, which.max)]
TOPK <- 35L
marker_genes <- unique(unlist(lapply(types, function(ct) {
  idx <- which(top_type == ct)
  names(sort(score[idx], decreasing = TRUE))[seq_len(min(TOPK, length(idx)))]
})))
if (length(marker_genes) < 1800L) {
  pad <- setdiff(names(sort(score, decreasing = TRUE)), marker_genes)
  marker_genes <- union(marker_genes, pad[seq_len(min(1800L - length(marker_genes), length(pad)))])
}
feature_genes <- union(marker_genes, intersect(CHECKPOINT8, clean_genes))
if (length(feature_genes) > 2000L) {
  rk <- order(-score[feature_genes])
  forced <- intersect(feature_genes, CHECKPOINT8)
  feature_genes <- union(forced, feature_genes[rk][seq_len(2000L - length(forced))])
}
overlap_genes <- intersect(CHECKPOINT8, feature_genes)
genes_no_cp <- setdiff(feature_genes, overlap_genes)
stopifnot(length(intersect(CHECKPOINT8, genes_no_cp)) == 0L)
message(sprintf("[09b] clean=%d | orig_features=%d | excluded_checkpoint8=%d | features_no8=%d",
                length(clean_genes), length(feature_genes), length(overlap_genes), length(genes_no_cp)))
rm(sc_cl, mean_in, srt, sc_for_clean); invisible(gc(verbose = FALSE))

# 3) Run BayesPrism with all 8 checkpoint genes excluded (seed = 42, identical params)
set.seed(42)
common_g <- intersect(intersect(rownames(ref_counts), rownames(counts_sp)), genes_no_cp)
bk <- t(as.matrix(counts_sp[common_g, , drop = FALSE]))
sc <- t(as.matrix(ref_counts[common_g, , drop = FALSE]))
keep <- colSums(sc) > 0 & colSums(bk) > 0
prism <- suppressMessages(BayesPrism::new.prism(
  reference = sc[, keep, drop = FALSE], mixture = bk[, keep, drop = FALSE],
  input.type = "count.matrix", cell.type.labels = ref_ct, cell.state.labels = ref_ct,
  key = NULL, outlier.cut = 0.01, outlier.fraction = 0.1))
bp_res <- suppressMessages(BayesPrism::run.prism(
  prism = prism, n.cores = 4L, update.gibbs = FALSE,
  gibbs.control = list(chain.length = 120L, burn.in = 60L, thinning = 2L)))
theta_no_cp <- BayesPrism::get.fraction(bp = bp_res, which.theta = "first", state.or.type = "type")
theta_no_cp <- theta_no_cp[clin$sample, , drop = FALSE]
rm(bk, sc, prism, bp_res); invisible(gc(verbose = FALSE))

# 4) From the EXACT same theta_no_cp, write fig3c_primary_sample_groups.tsv & fig3c_checkpoint_primary.tsv
anchor_vec <- as.numeric(theta_no_cp[, ANCHOR])
med_no8 <- stats::median(anchor_vec, na.rm = TRUE)
grp_no8 <- ifelse(anchor_vec > med_no8, "lpFib_high", "lpFib_low")  # STRICT > median

grp_df <- data.frame(
  sample = clin$sample,
  C10_lpFib_ABCA8_no8 = anchor_vec,
  lpFib_group_no8 = grp_no8,
  median_threshold_no8 = med_no8,
  stringsAsFactors = FALSE
)
for (g in CHECKPOINT8) {
  grp_df[[paste0(g, "_log2cpm1")]]   <- as.numeric(expr_log2cpm1[g, clin$sample])
  grp_df[[paste0(g, "_log2count1")]] <- as.numeric(expr_log2count1[g, clin$sample])
}
grp_tsv  <- file.path(TAB_DIR, "fig3c_primary_sample_groups.tsv")
prim_tsv <- file.path(TAB_DIR, "fig3c_checkpoint_primary.tsv")
fwrite(grp_df, grp_tsv, sep = "\t")

prim_df <- do.call(rbind, lapply(CHECKPOINT8, function(g) {
  v <- as.numeric(expr_log2cpm1[g, clin$sample])
  w <- suppressWarnings(stats::wilcox.test(v[grp_no8 == "lpFib_high"], v[grp_no8 == "lpFib_low"]))
  data.frame(
    gene = g,
    run = "primary_overlap_excluded",
    n_high = sum(grp_no8 == "lpFib_high"),
    n_low  = sum(grp_no8 == "lpFib_low"),
    median_high = stats::median(v[grp_no8 == "lpFib_high"], na.rm = TRUE),
    median_low  = stats::median(v[grp_no8 == "lpFib_low"], na.rm = TRUE),
    wilcox_p = w$p.value,
    stringsAsFactors = FALSE
  )
}))
prim_df$p_adj_BH <- stats::p.adjust(prim_df$wilcox_p, method = "BH")
prim_df$gene_excluded_from_features <- TRUE
prim_df$inference_role <- "primary_fig3c_inference"
prim_df$expr_scale <- "log2_CPM_plus_1"
prim_df$sample_groups_source <- "data_small/tables/fig3c_primary_sample_groups.tsv"
prim_df$audit_overlap_genes <- paste(overlap_genes, collapse = ",")
prim_df$n_overlap <- length(overlap_genes)
fwrite(prim_df, prim_tsv, sep = "\t")

# 5) Independent disk-only verification: reload ONLY fig3c_primary_sample_groups.tsv + tcga_brca_full_raw_counts.rds
rm(grp_df, prim_df, expr_log2cpm1, expr_log2count1, theta_no_cp); invisible(gc(verbose = FALSE))
chk_grp  <- fread(grp_tsv)
chk_prim <- fread(prim_tsv)
chk_cnt  <- readRDS(TCGA_COUNTS)
stopifnot(nrow(chk_grp) == 1081L, all(chk_grp$sample == colnames(chk_cnt)))

chk_lib <- Matrix::colSums(chk_cnt)
re_p <- numeric(length(CHECKPOINT8)); names(re_p) <- CHECKPOINT8
for (g in CHECKPOINT8) {
  raw_g <- as.numeric(chk_cnt[g, chk_grp$sample])
  v_cpm <- log2(raw_g / pmax(chk_lib[chk_grp$sample], 1) * 1e6 + 1)
  stopifnot(max(abs(v_cpm - chk_grp[[paste0(g, "_log2cpm1")]])) < 1e-10)
  re_p[g] <- suppressWarnings(stats::wilcox.test(
    v_cpm[chk_grp$lpFib_group_no8 == "lpFib_high"],
    v_cpm[chk_grp$lpFib_group_no8 == "lpFib_low"]
  )$p.value)
}
re_q <- stats::p.adjust(re_p, method = "BH")
m_idx <- match(CHECKPOINT8, chk_prim$gene)
p_diff <- max(abs(re_p - chk_prim$wilcox_p[m_idx]))
q_diff <- max(abs(re_q - chk_prim$p_adj_BH[m_idx]))
stopifnot(p_diff < 1e-12, q_diff < 1e-12)
message(sprintf("[09b-verify] 8/8 exact match PASS! max_p_diff=%.3e | max_q_diff=%.3e", p_diff, q_diff))

sha256_file <- function(p) {
  if (requireNamespace("digest", quietly = TRUE)) {
    digest::digest(file = p, algo = "sha256")
  } else {
    tolower(trimws(system2("certutil", c("-hashfile", p, "SHA256"), stdout = TRUE)[2]))
  }
}

receipt <- list(
  step = "09b_fig3c_primary_sample_groups",
  script = "src/09b_fig3c_primary_sample_groups.R",
  exit_code = 0L,
  finished_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
  seed = 42L,
  tcga_aliquot_filter = "01A_strict",
  n_samples = nrow(chk_grp),
  n_high = sum(chk_grp$lpFib_group_no8 == "lpFib_high"),
  n_low  = sum(chk_grp$lpFib_group_no8 == "lpFib_low"),
  n_features_no8 = length(genes_no_cp),
  excluded_checkpoint_genes = CHECKPOINT8,
  expr_scale_primary = "log2_CPM_plus_1",
  outputs = list(
    fig3c_primary_sample_groups = list(path = "data_small/tables/fig3c_primary_sample_groups.tsv", sha256 = sha256_file(grp_tsv)),
    fig3c_checkpoint_primary    = list(path = "data_small/tables/fig3c_checkpoint_primary.tsv",    sha256 = sha256_file(prim_tsv))
  ),
  verification = list(
    all_8_exact_match = TRUE,
    recomputed_p_max_diff = p_diff,
    recomputed_q_max_diff = q_diff,
    bh_q_by_gene = as.list(re_q)
  )
)
write_json(receipt, file.path(RUN_DIR, "fig3c_primary_group_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
message("[done] fig3c_primary_sample_groups.tsv + fig3c_checkpoint_primary.tsv + receipt verified.")
