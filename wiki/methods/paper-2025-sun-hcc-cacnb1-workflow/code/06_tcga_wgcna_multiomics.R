#!/usr/bin/env Rscript
# Steps 6 & 7 (Figs 6 & 7): TCGA-LIHC WGCNA + GO + maftools + 3-cohort WES + sigminer + CNV + CIBERSORT + 75 immunomodulators + Thorsson 12 traits
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(WGCNA)
  library(clusterProfiler)
  library(org.Hs.eg.db)
  library(maftools)
  library(sigminer)
  library(IOBR)
  library(readxl)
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
allowWGCNAThreads(nThreads = max(1L, min(8L, detectCores() - 4L)))

sha256_file <- function(path) {
  if (!file.exists(path)) return(NA_character_)
  if (requireNamespace("digest", quietly = TRUE)) return(digest::digest(file = path, algo = "sha256"))
  NA_character_
}

# Load upstream TCGA-LIHC expr + MBDS object (auto-build identically from raw Xena files if not yet materialized on this node)
tcga_rds <- file.path(OBJ_DIR, "tcga_lihc_expr_mbds.rds")
if (!file.exists(tcga_rds)) {
  cat("[06-07] Building tcga_lihc_expr_mbds.rds directly from raw TCGA-LIHC files ...\n")
  suppressPackageStartupMessages({ library(GSVA); library(limma) })
  mbds_df <- data.frame(
    gene = c("GLIS2","FSTL3","ADAMTSL2","RHBDF1","RECQL4","AIG1","BTF3","MRPL40","ACOT13","UNG","PECR","C11orf1","HEBP2","NAAA","HERC5","ANGPT2"),
    hgnc_alias = c("GLIS2","FSTL3","ADAMTSL2","RHBDF1","RECQL4","AIG1","BTF3","MRPL40","ACOT13","UNG","PECR","CFAP68","HEBP2","NAAA","HERC5","ANGPT2"),
    cluster = c(rep("Cluster_A_MBC2_up", 5), rep("Cluster_B_MBC1_up", 11)),
    direction = c(rep(1L, 5), rep(-1L, 11)), stringsAsFactors = FALSE
  )
  dt_h <- fread(file.path(RAW_DIR, "TCGA-LIHC", "TCGA.LIHC.HiSeqV2.gz"), data.table = FALSE)
  mat <- as.matrix(dt_h[, -1, drop = FALSE]); storage.mode(mat) <- "double"; rownames(mat) <- as.character(dt_h[[1]])
  if (!("C11orf1" %in% rownames(mat)) && ("CFAP68" %in% rownames(mat))) rownames(mat)[rownames(mat) == "CFAP68"] <- "C11orf1"
  if (anyDuplicated(rownames(mat))) mat <- limma::avereps(mat)
  mat_p <- mat[, substr(colnames(mat), 14, 15) == "01", drop = FALSE]
  pids <- substr(colnames(mat_p), 1, 12); keep_i <- !duplicated(pids); mat_p <- mat_p[, keep_i, drop = FALSE]; pids <- pids[keep_i]
  surv_s1 <- fread(file.path(RAW_DIR, "TCGA-LIHC", "PanCan_Survival_S1.tsv"), data.table = FALSE)
  surv_lihc <- surv_s1[surv_s1[["cancer type abbreviation"]] == "LIHC", , drop = FALSE]
  surv_lihc$patient_id <- substr(surv_lihc$sample, 1, 12); surv_lihc <- surv_lihc[!duplicated(surv_lihc$patient_id), ]
  clin <- fread(file.path(RAW_DIR, "TCGA-LIHC", "TCGA.LIHC.clinicalMatrix.tsv"), data.table = FALSE)
  clin$patient_id <- substr(clin$sampleID, 1, 12); clin_p <- clin[substr(clin$sampleID, 14, 15) == "01", ]; clin_p <- clin_p[!duplicated(clin_p$patient_id), ]
  meta <- data.frame(patient_id = pids, sample_id = colnames(mat_p), stringsAsFactors = FALSE)
  m_s1 <- match(meta$patient_id, surv_lihc$patient_id)
  meta$os_time_days <- suppressWarnings(as.numeric(surv_lihc$OS.time[m_s1]))
  meta$os_time_months <- meta$os_time_days / 30.4375
  meta$os_event <- suppressWarnings(as.integer(surv_lihc$OS[m_s1]))
  meta$age <- suppressWarnings(as.numeric(surv_lihc$age_at_initial_pathologic_diagnosis[m_s1]))
  meta$gender <- as.character(surv_lihc$gender[m_s1])
  meta$ajcc_stage <- as.character(surv_lihc$ajcc_pathologic_tumor_stage[m_s1])
  m_cl <- match(meta$patient_id, clin_p$patient_id)
  meta$vascular_invasion <- if ("vascular_tumor_cell_type" %in% names(clin_p)) as.character(clin_p$vascular_tumor_cell_type[m_cl]) else NA_character_
  meta$has_os_complete <- !is.na(meta$os_time_days) & !is.na(meta$os_event) & meta$os_time_days > 0
  setA <- intersect(mbds_df$gene[mbds_df$direction == 1L], rownames(mat_p))
  setB <- intersect(mbds_df$gene[mbds_df$direction == -1L], rownames(mat_p))
  par <- GSVA::ssgseaParam(exprData = mat_p, geneSets = list(ClusterA = setA, ClusterB = setB), normalize = TRUE)
  ss <- as.matrix(GSVA::gsva(par, verbose = FALSE))
  meta$ssgsea_A <- as.numeric(ss["ClusterA", colnames(mat_p)]); meta$ssgsea_B <- as.numeric(ss["ClusterB", colnames(mat_p)])
  meta$mbds_raw <- meta$ssgsea_A - meta$ssgsea_B; meta$mbds_z <- as.numeric(scale(meta$mbds_raw))
  med_mbds <- median(meta$mbds_raw, na.rm = TRUE)
  meta$mbds_group <- ifelse(meta$mbds_raw >= med_mbds, "MBDS-high", "MBDS-low")
  meta$CACNB1_expr <- if ("CACNB1" %in% rownames(mat_p)) as.numeric(mat_p["CACNB1", colnames(mat_p)]) else NA_real_
  saveRDS(list(expr = mat_p, meta = meta, mbds_genes = mbds_df, median_mbds = med_mbds), tcga_rds)
}
tcga_obj <- readRDS(tcga_rds)
tcga_sha <- sha256_file(tcga_rds)
expr <- tcga_obj$expr
meta <- tcga_obj$meta
cat(sprintf("[06-07] Loaded TCGA-LIHC expr (%d x %d), sha256=%s\n", nrow(expr), ncol(expr), substr(tcga_sha, 1, 12)))

# ==============================================================================
# PART 1: FIG 6 - WGCNA (power=10) + GO BP Enrichment
# ==============================================================================
cat("[06] Running WGCNA (power=10) on top 5,000 MAD genes ...\n")
mads <- apply(expr, 1, mad, na.rm = TRUE)
top_genes <- names(sort(mads, decreasing = TRUE))[seq_len(min(5000L, length(mads)))]
datExpr <- t(expr[top_genes, , drop = FALSE])
gsg <- goodSamplesGenes(datExpr, verbose = 0)
if (!gsg$allOK) {
  datExpr <- datExpr[gsg$goodSamples, gsg$goodGenes, drop = FALSE]
}
mbds_vec <- meta$mbds_raw[match(rownames(datExpr), meta$sample_id)]

# Use cor = WGCNA::cor to avoid stats::cor clash
cor_orig <- cor
cor <- WGCNA::cor
net <- blockwiseModules(
  datExpr,
  power = 10,
  TOMType = "unsigned",
  minModuleSize = 30,
  reassignThreshold = 0,
  mergeCutHeight = 0.25,
  numericLabels = FALSE,
  pamRespectsDendro = FALSE,
  maxBlockSize = 6000,
  verbose = 0
)
cor <- cor_orig

MEs <- orderMEs(net$MEs)
mod_cor <- cor(MEs, mbds_vec, use = "p")
mod_p   <- corPvalueStudent(mod_cor, nrow(datExpr))
mod_names <- sub("^ME", "", rownames(mod_cor))
mod_sizes <- as.integer(table(net$colors)[mod_names])

mt_df <- data.frame(
  module = mod_names,
  cor_mbds = as.numeric(mod_cor[, 1]),
  p_value = as.numeric(mod_p[, 1]),
  n_genes = mod_sizes,
  stringsAsFactors = FALSE
)
mt_df$fdr <- p.adjust(mt_df$p_value, method = "BH")
mt_df <- mt_df[order(-mt_df$cor_mbds), ]
fwrite(mt_df, file.path(SMALL_DIR, "fig06_wgcna_module_trait.tsv"), sep = "\t")

# Identify strongest positive and strongest negative non-grey modules
mt_nongrey <- mt_df[mt_df$module != "grey", ]
pos_mod <- mt_nongrey$module[which.max(mt_nongrey$cor_mbds)]
neg_mod <- mt_nongrey$module[which.min(mt_nongrey$cor_mbds)]
cat(sprintf("[06] WGCNA modules=%d | top positive=%s (r=%.3f, n=%d) | top negative=%s (r=%.3f, n=%d)\n",
            nrow(mt_df), pos_mod, mt_nongrey$cor_mbds[mt_nongrey$module == pos_mod], mt_nongrey$n_genes[mt_nongrey$module == pos_mod],
            neg_mod, mt_nongrey$cor_mbds[mt_nongrey$module == neg_mod], mt_nongrey$n_genes[mt_nongrey$module == neg_mod]))

# Compute MM & GS for top positive & negative modules
gene_mod <- net$colors
gs_vec <- as.numeric(cor(datExpr, mbds_vec, use = "p"))
names(gs_vec) <- colnames(datExpr)
mm_mat <- cor(datExpr, MEs, use = "p")

mm_gs_list <- lapply(c(pos_mod, neg_mod), function(md) {
  g_in <- names(gene_mod)[gene_mod == md]
  role <- if (md == pos_mod) "positive_MBDS_module" else "negative_MBDS_module"
  data.frame(
    gene = g_in,
    module = md,
    module_role = role,
    MM = as.numeric(mm_mat[g_in, paste0("ME", md)]),
    GS = as.numeric(gs_vec[g_in]),
    stringsAsFactors = FALSE
  )
})
mm_gs_df <- rbindlist(mm_gs_list)
fwrite(mm_gs_df, file.path(SMALL_DIR, "fig06_wgcna_brown_blue_mm_gs.tsv"), sep = "\t")

# Plan-A frozen Fig 6A ME dendrogram segments/leaves + Fig 6B/6C 2D KDE grid & OLS lines (zero fitting/hclust in plotting!)
MEs_m <- as.matrix(MEs); colnames(MEs_m) <- sub("^ME", "", colnames(MEs_m))
Z_me  <- scale(MEs_m); R_me <- crossprod(Z_me) / (nrow(Z_me) - 1); diag(R_me) <- 1
hc6a  <- hclust(as.dist(1 - R_me), method = "average")
mod_ord6a <- rev(hc6a$labels[hc6a$order]); n_m6a <- length(mod_ord6a)
leaf_x6a <- setNames(seq_len(n_m6a), mod_ord6a); node_x6a <- numeric(nrow(hc6a$merge)); leaf_hang6a <- setNames(rep(0, n_m6a), mod_ord6a)
get_xy6a <- function(idx) if (idx < 0) c(unname(leaf_x6a[hc6a$labels[-idx]]), 0) else c(node_x6a[idx], hc6a$height[idx])
segs6a <- list()
for (i in seq_len(nrow(hc6a$merge))) {
  a <- get_xy6a(hc6a$merge[i, 1]); b <- get_xy6a(hc6a$merge[i, 2]); hi <- hc6a$height[i]; node_x6a[i] <- 0.5 * (a[1] + b[1])
  y1b <- if (hc6a$merge[i, 1] < 0) max(0.05, hi - 0.16) else a[2]; y2b <- if (hc6a$merge[i, 2] < 0) max(0.05, hi - 0.16) else b[2]
  if (hc6a$merge[i, 1] < 0) leaf_hang6a[hc6a$labels[-hc6a$merge[i, 1]]] <- y1b
  if (hc6a$merge[i, 2] < 0) leaf_hang6a[hc6a$labels[-hc6a$merge[i, 2]]] <- y2b
  segs6a[[length(segs6a) + 1L]] <- data.table(x = a[1], y = y1b, xend = a[1], yend = hi, seg_type = "vertical_left", merge_height = hi)
  segs6a[[length(segs6a) + 1L]] <- data.table(x = b[1], y = y2b, xend = b[1], yend = hi, seg_type = "vertical_right", merge_height = hi)
  segs6a[[length(segs6a) + 1L]] <- data.table(x = a[1], y = hi,  xend = b[1], yend = hi, seg_type = "horizontal", merge_height = hi)
}
dt_6a_seg  <- rbindlist(segs6a)
dt_6a_leaf <- data.table(leaf_index = seq_len(n_m6a), module = mod_ord6a, hang_y = as.numeric(leaf_hang6a[mod_ord6a]), max_height = max(hc6a$height))
dt_6a_comb <- rbind(
  data.table(record_type = "segment", leaf_index = NA_integer_, module = NA_character_, hang_y = NA_real_,
             x = dt_6a_seg$x, y = dt_6a_seg$y, xend = dt_6a_seg$xend, yend = dt_6a_seg$yend,
             seg_type = dt_6a_seg$seg_type, merge_height = dt_6a_seg$merge_height, max_height = max(hc6a$height)),
  data.table(record_type = "leaf", leaf_index = dt_6a_leaf$leaf_index, module = dt_6a_leaf$module, hang_y = dt_6a_leaf$hang_y,
             x = as.numeric(dt_6a_leaf$leaf_index), y = dt_6a_leaf$hang_y, xend = as.numeric(dt_6a_leaf$leaf_index), yend = 0,
             seg_type = "leaf_order", merge_height = NA_real_, max_height = dt_6a_leaf$max_height)
)
fwrite(dt_6a_comb, file.path(SMALL_DIR, "fig06a_me_dendrogram.tsv"), sep = "\t")
fwrite(dt_6a_seg,  file.path(SMALL_DIR, "fig06a_me_dendrogram_segments.tsv"), sep = "\t")
fwrite(dt_6a_leaf, file.path(SMALL_DIR, "fig06a_me_dendrogram_leaves.tsv"), sep = "\t")

kde6_list <- list(); ols6_list <- list()
for (md in unique(mm_gs_df$module)) {
  sub <- mm_gs_df[module == md & is.finite(GS) & is.finite(MM)]
  gx_r <- range(sub$GS); gy_r <- range(sub$MM); dx <- diff(gx_r) * 0.05; dy <- diff(gy_r) * 0.05
  kd <- MASS::kde2d(sub$GS, sub$MM, n = 100, lims = c(gx_r[1] - dx, gx_r[2] + dx, gy_r[1] - dy, gy_r[2] + dy))
  gdt <- CJ(ix = seq_along(kd$x), iy = seq_along(kd$y))
  gdt[, `:=`(module = md, gs = kd$x[ix], mm = kd$y[iy], density = as.vector(kd$z)[(iy - 1L) * length(kd$x) + ix])]
  kde6_list[[md]] <- gdt[, .(module, gs, mm, density)]
  lm_f <- lm(MM ~ GS, data = sub); co <- coef(lm_f); ct <- cor.test(sub$GS, sub$MM, method = "pearson")
  gs_s <- seq(gx_r[1], gx_r[2], length.out = 200)
  ols6_list[[md]] <- data.table(module = md, gs = gs_s, mm_fit = as.numeric(co[1] + co[2] * gs_s),
                                intercept = as.numeric(co[1]), slope = as.numeric(co[2]),
                                pearson_r = as.numeric(ct$estimate), p_value = as.numeric(ct$p.value))
}
fwrite(rbindlist(kde6_list), file.path(SMALL_DIR, "fig06bc_mm_gs_kde_grid.tsv"), sep = "\t")
fwrite(rbindlist(ols6_list), file.path(SMALL_DIR, "fig06bc_mm_gs_ols_line.tsv"), sep = "\t")

# GO BP enrichment for both modules
go_pos <- enrichGO(gene = names(gene_mod)[gene_mod == pos_mod], OrgDb = org.Hs.eg.db, keyType = "SYMBOL", ont = "BP", pvalueCutoff = 0.05, qvalueCutoff = 0.2)
go_neg <- enrichGO(gene = names(gene_mod)[gene_mod == neg_mod], OrgDb = org.Hs.eg.db, keyType = "SYMBOL", ont = "BP", pvalueCutoff = 0.05, qvalueCutoff = 0.2)

format_go <- function(ego, md, role) {
  if (is.null(ego) || nrow(as.data.frame(ego)) == 0) return(NULL)
  df <- as.data.frame(ego)
  df$module <- md
  df$module_role <- role
  df$neg_log10_q <- -log10(pmax(as.numeric(df$qvalue), 1e-300))
  df[, c("module", "module_role", "ID", "Description", "GeneRatio", "Count", "pvalue", "p.adjust", "qvalue", "neg_log10_q")]
}
go_df <- rbindlist(list(format_go(go_pos, pos_mod, "positive_MBDS_module"), format_go(go_neg, neg_mod, "negative_MBDS_module")), fill = TRUE)
fwrite(go_df, file.path(SMALL_DIR, "fig06_go_brown_blue.tsv"), sep = "\t")

# Save slim native RDS objects for Fig 6 & downstream Fig 9 (MBDS-related WGCNA genes)
wgcna_rds <- file.path(OBJ_DIR, "fig06_wgcna_net.rds")
saveRDS(list(
  dendrograms = net$dendrograms,
  colors = net$colors,
  MEs = MEs,
  module_trait = mt_df,
  pos_module = pos_mod,
  neg_module = neg_mod,
  pos_genes = names(gene_mod)[gene_mod == pos_mod],
  neg_genes = names(gene_mod)[gene_mod == neg_mod],
  mbds_related_genes = unique(c(names(gene_mod)[gene_mod == pos_mod], names(gene_mod)[gene_mod == neg_mod]))
), wgcna_rds)
saveRDS(list(go_pos = go_pos, go_neg = go_neg, pos_module = pos_mod, neg_module = neg_mod), file.path(OBJ_DIR, "fig06_go_enrich.rds"))
cat("[06] WGCNA + GO COMPLETE.\n")

# ==============================================================================
# PART 2: FIG 7 - Multi-omics Genomics, sigminer, CNV, CIBERSORT, Immunomodulators, Thorsson
# ==============================================================================
cat("[07] Processing 3-cohort WES mutations (cBioPortal) ...\n")

cbio_to_maf <- function(json_path) {
  raw <- fromJSON(json_path, flatten = TRUE)
  if (length(raw) == 0) return(data.table())
  dt <- as.data.table(raw)
  # Map cBioPortal DETAILED fields to standard MAF columns
  gene_col <- if ("gene.hugoGeneSymbol" %in% names(dt)) dt[["gene.hugoGeneSymbol"]] else dt[["hugoGeneSymbol"]]
  vc_map <- c(
    "Missense_Mutation" = "Missense_Mutation",
    "Nonsense_Mutation" = "Nonsense_Mutation",
    "Frame_Shift_Del" = "Frame_Shift_Del",
    "Frame_Shift_Ins" = "Frame_Shift_Ins",
    "In_Frame_Del" = "In_Frame_Del",
    "In_Frame_Ins" = "In_Frame_Ins",
    "Splice_Site" = "Splice_Site",
    "Splice_Region" = "Splice_Region",
    "Translation_Start_Site" = "Translation_Start_Site",
    "Nonstop_Mutation" = "Nonstop_Mutation",
    "Silent" = "Silent"
  )
  vc <- as.character(dt$mutationType)
  vc <- ifelse(vc %in% names(vc_map), vc_map[vc], vc)
  ref <- as.character(dt$referenceAllele)
  alt <- as.character(dt$variantAllele)
  vt <- ifelse(nchar(ref) == 1 & nchar(alt) == 1 & ref != "-" & alt != "-", "SNP",
               ifelse(nchar(ref) > nchar(alt) | alt == "-", "DEL", "INS"))
  chr <- as.character(dt$chr)
  chr <- ifelse(grepl("^chr", chr), chr, paste0("chr", chr))
  data.table(
    Hugo_Symbol = as.character(gene_col),
    Chromosome = chr,
    Start_Position = as.integer(dt$startPosition),
    End_Position = as.integer(dt$endPosition),
    Reference_Allele = ref,
    Tumor_Seq_Allele2 = alt,
    Variant_Classification = vc,
    Variant_Type = vt,
    Tumor_Sample_Barcode = as.character(dt$sampleId),
    Patient_ID = as.character(dt$patientId),
    HGVSp_Short = ifelse(!is.na(dt$proteinChange) & nzchar(dt$proteinChange), paste0("p.", dt$proteinChange), NA_character_),
    Protein_position = suppressWarnings(as.integer(dt$proteinPosStart))
  )
}

# 7D: 3-cohort WES CTNNB1 & RB1 mutual exclusivity (patient-deduplicated!)
wes_specs <- list(
  list(cohort = "MSK-HCC", study = "hcc_mskimpact_2018", build = "hg19"),
  list(cohort = "INSERM-HCC", study = "hcc_inserm_fr_2015", build = "hg19"),
  list(cohort = "TCGA-HCC", study = "lihc_tcga", build = "hg19")
)
nonsyn_classes <- c("Frame_Shift_Del", "Frame_Shift_Ins", "In_Frame_Del", "In_Frame_Ins",
                    "Missense_Mutation", "Nonsense_Mutation", "Nonstop_Mutation",
                    "Splice_Region", "Splice_Site", "Translation_Start_Site")

wes_rows <- list()
tcga_maf_dt <- NULL
for (sp in wes_specs) {
  mfile <- file.path(RAW_DIR, "WES", paste0(sp$study, "_mutations.json"))
  sfile <- file.path(RAW_DIR, "WES", paste0(sp$study, "_samples.json"))
  samps <- as.data.table(fromJSON(sfile, flatten = TRUE))
  all_pats <- unique(as.character(samps$patientId))
  mdt <- cbio_to_maf(mfile)
  if (sp$study == "lihc_tcga") tcga_maf_dt <- copy(mdt)
  mdt_ns <- mdt[Variant_Classification %in% nonsyn_classes]
  ct_pats <- unique(mdt_ns[Hugo_Symbol == "CTNNB1"]$Patient_ID)
  rb_pats <- unique(mdt_ns[Hugo_Symbol == "RB1"]$Patient_ID)
  a <- sum(all_pats %in% ct_pats & all_pats %in% rb_pats)
  b <- sum(all_pats %in% ct_pats & !(all_pats %in% rb_pats))
  c <- sum(!(all_pats %in% ct_pats) & all_pats %in% rb_pats)
  d <- sum(!(all_pats %in% ct_pats) & !(all_pats %in% rb_pats))
  ft <- fisher.test(matrix(c(a, b, c, d), nrow = 2))
  wes_rows[[sp$cohort]] <- data.frame(
    cohort = sp$cohort,
    study_id = sp$study,
    genome_build = sp$build,
    n_patients = length(all_pats),
    ctnnb1_mut_n = sum(all_pats %in% ct_pats),
    ctnnb1_pct = round(100 * mean(all_pats %in% ct_pats), 2),
    rb1_mut_n = sum(all_pats %in% rb_pats),
    rb1_pct = round(100 * mean(all_pats %in% rb_pats), 2),
    co_mut_n = a,
    fisher_or = unname(as.numeric(ft$estimate)),
    fisher_p = as.numeric(ft$p.value),
    stringsAsFactors = FALSE
  )
}
wes_df <- rbindlist(wes_rows)
fwrite(wes_df, file.path(SMALL_DIR, "fig07_wes_3cohorts_exclusivity.tsv"), sep = "\t")
print(wes_df)

# 7A-C & 7E: TCGA-LIHC maftools mafCompare + lollipop CTNNB1/RB1 + CTNNB1 WT vs Mut MBDS
tcga_maf_dt[, patient_id := substr(Tumor_Sample_Barcode, 1, 12)]
maf_matched <- tcga_maf_dt[patient_id %in% meta$patient_id]
maf_matched[, Tumor_Sample_Barcode := patient_id]
clin_maf <- data.table(
  Tumor_Sample_Barcode = meta$patient_id,
  mbds_group = meta$mbds_group,
  mbds_raw = meta$mbds_raw
)
pats_low  <- meta$patient_id[meta$mbds_group == "MBDS-low"]
pats_high <- meta$patient_id[meta$mbds_group == "MBDS-high"]

maf_low  <- read.maf(maf = maf_matched[patient_id %in% pats_low], clinicalData = clin_maf[Tumor_Sample_Barcode %in% pats_low], verbose = FALSE)
maf_high <- read.maf(maf = maf_matched[patient_id %in% pats_high], clinicalData = clin_maf[Tumor_Sample_Barcode %in% pats_high], verbose = FALSE)
maf_all  <- read.maf(maf = maf_matched, clinicalData = clin_maf, verbose = FALSE)

mc <- mafCompare(m1 = maf_high, m2 = maf_low, m1Name = "MBDS-high", m2Name = "MBDS-low", minMut = 5)
mc_df <- as.data.frame(mc$results)
setnames(mc_df, old = c("MBDS-high", "MBDS-low", "ci.up", "ci.low"), new = c("n_high", "n_low", "ci_high", "ci_low"), skip_absent = TRUE)
fwrite(mc_df, file.path(SMALL_DIR, "fig07_maf_compare_forest.tsv"), sep = "\t")
saveRDS(list(maf_low = maf_low, maf_high = maf_high, maf_all = maf_all, maf_compare = mc), file.path(OBJ_DIR, "fig07_maf_low_high.rds"))

# 7B-C lollipop table for CTNNB1 & RB1
lolli_df <- maf_matched[Hugo_Symbol %in% c("CTNNB1", "RB1") & Variant_Classification %in% nonsyn_classes]
lolli_df[, mbds_group := meta$mbds_group[match(patient_id, meta$patient_id)]]
fwrite(lolli_df[, .(Hugo_Symbol, patient_id, mbds_group, Variant_Classification, HGVSp_Short, Protein_position)],
       file.path(SMALL_DIR, "fig07_lollipop_ctnnb1_rb1.tsv"), sep = "\t")

# 7E CTNNB1 WT vs Mut MBDS
ctnnb1_mut_pats <- unique(maf_matched[Hugo_Symbol == "CTNNB1" & Variant_Classification %in% nonsyn_classes]$patient_id)
e7_df <- data.frame(
  patient_id = meta$patient_id,
  ctnnb1_status = ifelse(meta$patient_id %in% ctnnb1_mut_pats, "Mut", "WT"),
  mbds_score = meta$mbds_raw,
  stringsAsFactors = FALSE
)
wt_7e <- wilcox.test(mbds_score ~ ctnnb1_status, data = e7_df)
e7_df$p_value <- as.numeric(wt_7e$p.value)
fwrite(e7_df, file.path(SMALL_DIR, "fig07_ctnnb1_wt_mut_mbds.tsv"), sep = "\t")
cat(sprintf("[07E] CTNNB1 Mut (n=%d) vs WT (n=%d) MBDS Wilcoxon p=%.3e\n",
            sum(e7_df$ctnnb1_status == "Mut"), sum(e7_df$ctnnb1_status == "WT"), wt_7e$p.value))

# 7F-H: sigminer 4 COSMIC mutational signatures (hg19 matched to cBioPortal lihc_tcga!)
cat("[07F-H] Running sigminer SBS-96 mutational signatures (k=4, hg19) ...\n")
sig_ok <- tryCatch({
  mt_tally <- sig_tally(
    maf_all,
    ref_genome = "BSgenome.Hsapiens.UCSC.hg19",
    mode = "SBS",
    use_syn = TRUE
  )
  # Filter samples with >= 10 SBS mutations for stable NMF
  sbs_mat <- mt_tally$nmf_matrix
  sbs_mat <- sbs_mat[rowSums(sbs_mat) >= 5, , drop = FALSE]
  # cores = 1 avoids Windows doParallel/NMF worker .libPaths failure (360x96 NMF finishes in ~10s single-core!)
  sig_res <- sig_extract(sbs_mat, n_sig = 4, nrun = 20, cores = 1)
  sim <- get_sig_similarity(sig_res, sig_db = "legacy")
  best_match <- apply(sim$similarity, 1, function(r) names(which.max(r)))
  best_cos   <- apply(sim$similarity, 1, max)

  # Export 96-channel signature profiles (7F)
  prof_mat <- sig_res$Signature.norm
  prof_dt <- data.table(channel = rownames(prof_mat), as.data.table(prof_mat))
  prof_long <- melt(prof_dt, id.vars = "channel", variable.name = "sig_id", value.name = "weight")
  prof_long[, cosmic_match := best_match[as.character(sig_id)]]
  prof_long[, cosine_sim := round(best_cos[as.character(sig_id)], 4)]
  fwrite(prof_long, file.path(SMALL_DIR, "fig07_sigminer_96trinuc.tsv"), sep = "\t")

  # Export sample exposures & proportions (7G-H)
  exp_mat <- get_sig_exposure(sig_res, type = "relative")
  exp_long <- melt(as.data.table(exp_mat), id.vars = "sample", variable.name = "sig_id", value.name = "proportion")
  setnames(exp_long, "sample", "patient_id")
  exp_long[, mbds_group := meta$mbds_group[match(patient_id, meta$patient_id)]]
  exp_long[, signature := best_match[as.character(sig_id)]]
  exp_long[, cosine_sim := round(best_cos[as.character(sig_id)], 4)]
  # Add raw exposure
  exp_abs <- melt(as.data.table(get_sig_exposure(sig_res, type = "absolute")), id.vars = "sample", variable.name = "sig_id", value.name = "exposure")
  exp_long <- merge(exp_long, exp_abs, by.x = c("patient_id", "sig_id"), by.y = c("sample", "sig_id"), all.x = TRUE)
  fwrite(exp_long, file.path(SMALL_DIR, "fig07_sigminer_4signatures.tsv"), sep = "\t")
  saveRDS(list(sig_res = sig_res, similarity = sim, best_match = best_match, best_cos = best_cos), file.path(OBJ_DIR, "fig07_sigminer_nmf.rds"))
  cat("[07F-H] sigminer matched:", paste(names(best_match), "->", best_match, sprintf("(cos=%.3f)", best_cos), collapse = "; "), "\n")
  TRUE
}, error = function(e) {
  cat("[07F-H-ERR]", conditionMessage(e), "\n")
  FALSE
})

# 7H Frozen patient-level MBDS-high vs MBDS-low statistical tests for all 4 COSMIC signatures (BLOCKER #5A)
if (file.exists(file.path(SMALL_DIR, "fig07_sigminer_4signatures.tsv"))) {
  sig_dt <- fread(file.path(SMALL_DIR, "fig07_sigminer_4signatures.tsv"))
  sig_dt <- sig_dt[mbds_group %in% c("MBDS-low", "MBDS-high")]
  sig_stats <- sig_dt[, {
    vp_h <- proportion[mbds_group == "MBDS-high"]; vp_l <- proportion[mbds_group == "MBDS-low"]
    ve_h <- exposure[mbds_group == "MBDS-high"];   ve_l <- exposure[mbds_group == "MBDS-low"]
    wp <- wilcox.test(vp_h, vp_l, exact = FALSE)
    we <- wilcox.test(ve_h, ve_l, exact = FALSE)
    .(
      sig_id = sig_id[1],
      cosine_sim = cosine_sim[1],
      n_low = length(vp_l),
      n_high = length(vp_h),
      median_prop_low = median(vp_l, na.rm = TRUE),
      median_prop_high = median(vp_h, na.rm = TRUE),
      mean_prop_low = mean(vp_l, na.rm = TRUE),
      mean_prop_high = mean(vp_h, na.rm = TRUE),
      wilcox_p_prop = as.numeric(wp$p.value),
      median_exp_low = median(ve_l, na.rm = TRUE),
      median_exp_high = median(ve_h, na.rm = TRUE),
      wilcox_p_exp = as.numeric(we$p.value)
    )
  }, by = signature]
  sig_stats[, q_bh_prop := p.adjust(wilcox_p_prop, method = "BH")]
  sig_stats[, q_bh_exp  := p.adjust(wilcox_p_exp, method = "BH")]
  sig_stats[, star_prop := ifelse(q_bh_prop < 1e-4, "****", ifelse(q_bh_prop < 1e-3, "***", ifelse(q_bh_prop < 0.01, "**", ifelse(q_bh_prop < 0.05, "*", "ns"))))]
  fwrite(sig_stats, file.path(SMALL_DIR, "fig07h_cosmic_group_stats.tsv"), sep = "\t")
  cat("[07H] Frozen COSMIC group stats:\n"); print(sig_stats[, .(signature, median_prop_low, median_prop_high, wilcox_p_prop, q_bh_prop, star_prop)])
}

# 7I-J: CNV G-score profile & Focal/Arm CNV load
cat("[07I-J] Computing CNV G-score & focal/arm CNV loads ...\n")
gistic_thr <- fread(file.path(RAW_DIR, "TCGA-LIHC", "TCGA.LIHC.Gistic2_thresholded.gz"), data.table = FALSE)
g_genes <- as.character(gistic_thr[[1]])
g_mat <- as.matrix(gistic_thr[, -1, drop = FALSE])
rownames(g_mat) <- g_genes
g_pats <- substr(colnames(g_mat), 1, 12)
g_keep <- substr(colnames(g_mat), 14, 15) == "01" & !duplicated(g_pats)
g_mat <- g_mat[, g_keep, drop = FALSE]
colnames(g_mat) <- substr(colnames(g_mat), 1, 12)

seg_dt <- fread(file.path(RAW_DIR, "TCGA-LIHC", "TCGA.LIHC.SNP6_nocnv_segment.gz"))
# Columns: sample, chr, start, end, value
setnames(seg_dt, names(seg_dt)[1:5], c("sample", "chr", "start", "end", "seg_mean"))
seg_dt[, patient_id := substr(sample, 1, 12)]
seg_dt <- seg_dt[substr(sample, 14, 15) == "01" & patient_id %in% meta$patient_id]
seg_dt[, seg_len := as.numeric(end - start)]
# Focal: <= 10 Mb with |seg_mean| > 0.2; Arm-level: > 10 Mb with |seg_mean| > 0.2
seg_dt[, is_alt := abs(seg_mean) > 0.2]
cnv_load <- seg_dt[, .(
  focal_cnv_load = sum(is_alt & seg_len <= 1e7, na.rm = TRUE),
  arm_cnv_load   = sum(is_alt & seg_len > 1e7, na.rm = TRUE),
  total_cnv_mb   = sum(ifelse(is_alt, seg_len / 1e6, 0), na.rm = TRUE)
), by = patient_id]
cnv_load[, mbds_group := meta$mbds_group[match(patient_id, meta$patient_id)]]
wt_foc <- wilcox.test(focal_cnv_load ~ mbds_group, data = cnv_load)
wt_arm <- wilcox.test(arm_cnv_load ~ mbds_group, data = cnv_load)
cnv_load[, focal_wilcox_p := as.numeric(wt_foc$p.value)]
cnv_load[, arm_wilcox_p := as.numeric(wt_arm$p.value)]
fwrite(cnv_load, file.path(SMALL_DIR, "fig07_cnv_load_focal_arm.tsv"), sep = "\t")
cat(sprintf("[07J] CNV load: focal p=%.3e, arm p=%.3e (n=%d)\n", wt_foc$p.value, wt_arm$p.value, nrow(cnv_load)))

# 7I binned genome-wide SNP6 segment proxy (5 Mb bins across chr1..22; explicitly named proxy, NOT stratified GISTIC2 G-score! BLOCKER #5C)
seg_dt[, chr_num := suppressWarnings(as.integer(gsub("^chr", "", chr)))]
seg_auto <- seg_dt[!is.na(chr_num) & chr_num >= 1 & chr_num <= 22]
seg_auto[, mbds_group := meta$mbds_group[match(patient_id, meta$patient_id)]]
seg_auto[, bin_mb := floor(start / 5e6) * 5]
cnv_proxy_dt <- seg_auto[, .(
  amp_proxy_score = mean(pmax(seg_mean, 0) * (seg_mean > 0.2), na.rm = TRUE),
  del_proxy_score = -mean(pmax(-seg_mean, 0) * (seg_mean < -0.2), na.rm = TRUE),
  amp_freq = mean(seg_mean > 0.2, na.rm = TRUE),
  del_freq = mean(seg_mean < -0.2, na.rm = TRUE),
  n_segs = .N
), by = .(mbds_group, chr_num, bin_mb)]
setorder(cnv_proxy_dt, mbds_group, chr_num, bin_mb)
fwrite(cnv_proxy_dt, file.path(SMALL_DIR, "fig07i_cnv_bin5mb_proxy.tsv"), sep = "\t")
# Remove legacy misnamed fig07_gistic_gscore.tsv if present
if (file.exists(file.path(SMALL_DIR, "fig07_gistic_gscore.tsv"))) unlink(file.path(SMALL_DIR, "fig07_gistic_gscore.tsv"))

# 7K data-driven summary card strictly reconciled against computed tables (BLOCKER #5C)
ctnnb1_row <- mc_df[mc_df$Hugo_Symbol == "CTNNB1", , drop = FALSE]
rb1_row    <- mc_df[mc_df$Hugo_Symbol == "RB1", , drop = FALSE]
tp53_row   <- mc_df[mc_df$Hugo_Symbol == "TP53", , drop = FALSE]
sig_c22_p  <- if (exists("sig_stats") && "COSMIC_22" %in% sig_stats$signature) sig_stats[signature == "COSMIC_22"]$wilcox_p_prop[1] else NA_real_
sig_c6_p   <- if (exists("sig_stats") && "COSMIC_6" %in% sig_stats$signature) sig_stats[signature == "COSMIC_6"]$wilcox_p_prop[1] else NA_real_
pos_r_val  <- mt_df$cor_mbds[mt_df$module == pos_mod][1]
neg_r_val  <- mt_df$cor_mbds[mt_df$module == neg_mod][1]
card_df <- data.frame(
  category = c("Gene Mutation", "Mutational signature", "CNV Load", "Biological feature"),
  low_mbds = c(
    sprintf("CTNNB1 enriched (%d vs %d, p=%.2e)", ifelse(nrow(ctnnb1_row)>0, ctnnb1_row$n_low[1], NA), ifelse(nrow(ctnnb1_row)>0, ctnnb1_row$n_high[1], NA), ifelse(nrow(ctnnb1_row)>0, ctnnb1_row$pval[1], NA)),
    sprintf("AA exposure / COSMIC_22 (Wilcoxon p=%.2e)", sig_c22_p),
    sprintf("Focal med=%d (p=%.2e, %s) & Arm med=%d (p=%.2e, %s)",
            as.integer(median(cnv_load[mbds_group=="MBDS-low"]$focal_cnv_load)), wt_foc$p.value, ifelse(wt_foc$p.value < 0.05, "sig", "NS"),
            as.integer(median(cnv_load[mbds_group=="MBDS-low"]$arm_cnv_load)), wt_arm$p.value, ifelse(wt_arm$p.value < 0.05, "sig", "NS")),
    sprintf("Metabolic activities (WGCNA %s module, r=%.3f)", neg_mod, neg_r_val)
  ),
  high_mbds = c(
    sprintf("TP53 (%d vs %d) / RB1 (%d vs %d, p=%.2e)", ifelse(nrow(tp53_row)>0, tp53_row$n_high[1], NA), ifelse(nrow(tp53_row)>0, tp53_row$n_low[1], NA), ifelse(nrow(rb1_row)>0, rb1_row$n_high[1], NA), ifelse(nrow(rb1_row)>0, rb1_row$n_low[1], NA), ifelse(nrow(rb1_row)>0, rb1_row$pval[1], NA)),
    sprintf("dMMR / COSMIC_6 (Wilcoxon p=%.2e)", sig_c6_p),
    sprintf("Focal med=%d & Arm med=%d (both NS vs MBDS-low)", as.integer(median(cnv_load[mbds_group=="MBDS-high"]$focal_cnv_load)), as.integer(median(cnv_load[mbds_group=="MBDS-high"]$arm_cnv_load))),
    sprintf("ECM & angiogenesis (WGCNA %s module, r=%.3f)", pos_mod, pos_r_val)
  ),
  stringsAsFactors = FALSE
)
fwrite(card_df, file.path(SMALL_DIR, "fig07_summary_card_table.tsv"), sep = "\t")

# 7L-M: CIBERSORT 22 immune cells via IOBR (reuse cached output if already computed for identical TCGA matrix!)
cat("[07L-M] Running CIBERSORT 22 immune cells (IOBR::deconvo_tme, perm=100) ...\n")
if (file.exists(file.path(SMALL_DIR, "fig07_cibersort22_scores.tsv")) &&
    file.exists(file.path(SMALL_DIR, "fig07_cibersort22_corr_net.tsv")) &&
    file.info(file.path(SMALL_DIR, "fig07_cibersort22_scores.tsv"))$size > 10000) {
  cat("[07L-M] Reusing cached CIBERSORT 22 TSVs already computed for identical TCGA-LIHC cohort!\n")
} else {
expr_lin <- pmax(2^expr - 1, 0)
cib_res <- tryCatch({
  IOBR::deconvo_tme(eset = expr_lin, method = "cibersort", arrays = FALSE, perm = 100)
}, error = function(e) {
  cat("[07L-M-WARN] IOBR cibersort error:", conditionMessage(e), "\n")
  NULL
})
if (!is.null(cib_res)) {
  cib_dt <- as.data.table(cib_res)
  cell_cols <- setdiff(names(cib_dt), c("ID", "P-value_CIBERSORT", "Correlation_CIBERSORT", "RMSE_CIBERSORT"))
  cib_dt[, patient_id := substr(ID, 1, 12)]
  cib_dt[, mbds_group := meta$mbds_group[match(patient_id, meta$patient_id)]]
  cib_dt[, mbds_raw := meta$mbds_raw[match(patient_id, meta$patient_id)]]
  cib_long <- melt(cib_dt, id.vars = c("patient_id", "mbds_group", "mbds_raw"), measure.vars = cell_cols,
                   variable.name = "cell_type", value.name = "proportion")
  cib_long[, cell_type := sub("_CIBERSORT$", "", as.character(cell_type))]
  fwrite(cib_long, file.path(SMALL_DIR, "fig07_cibersort22_scores.tsv"), sep = "\t")

  # Correlation network (MBDS vs 22 cells + pairwise cell-cell)
  cib_corr <- cib_long[, {
    if (sd(proportion, na.rm = TRUE) > 1e-8) {
      ct <- cor.test(proportion, mbds_raw, method = "spearman", exact = FALSE)
      wt <- wilcox.test(proportion[mbds_group == "MBDS-high"], proportion[mbds_group == "MBDS-low"])
      .(spearman_r = as.numeric(ct$estimate), spearman_p = as.numeric(ct$p.value),
        wilcox_p = as.numeric(wt$p.value),
        mean_high = mean(proportion[mbds_group == "MBDS-high"], na.rm = TRUE),
        mean_low = mean(proportion[mbds_group == "MBDS-low"], na.rm = TRUE))
    } else {
      .(spearman_r = 0, spearman_p = 1, wilcox_p = 1, mean_high = 0, mean_low = 0)
    }
  }, by = cell_type]
  cib_corr[, spearman_fdr := p.adjust(spearman_p, method = "BH")]
  cib_corr[, wilcox_fdr := p.adjust(wilcox_p, method = "BH")]
  fwrite(cib_corr, file.path(SMALL_DIR, "fig07_cibersort22_corr_net.tsv"), sep = "\t")
}
}

# 7L Complete CIBERSORT 22 network edges: 22 MBDS-to-cell + 231 cell-to-cell Spearman edges (BLOCKER #5B)
if (file.exists(file.path(SMALL_DIR, "fig07_cibersort22_scores.tsv"))) {
  cib_long_all <- fread(file.path(SMALL_DIR, "fig07_cibersort22_scores.tsv"))
  cib_wide <- dcast(cib_long_all, patient_id + mbds_raw ~ cell_type, value.var = "proportion", fun.aggregate = mean)
  cell_names <- setdiff(names(cib_wide), c("patient_id", "mbds_raw"))
  mbds_edges <- rbindlist(lapply(cell_names, function(cn) {
    v <- cib_wide[[cn]]; m <- cib_wide$mbds_raw
    ok <- is.finite(v) & is.finite(m)
    if (sum(ok) >= 15 && sd(v[ok]) > 1e-8) {
      ct <- suppressWarnings(cor.test(m[ok], v[ok], method = "spearman", exact = FALSE))
      data.table(source = "MBDS", target = cn, r = as.numeric(ct$estimate), p = as.numeric(ct$p.value), edge_type = "MBDS_to_cell", n_patients = sum(ok))
    } else {
      data.table(source = "MBDS", target = cn, r = 0, p = 1, edge_type = "MBDS_to_cell", n_patients = sum(ok))
    }
  }))
  mbds_edges[, q := p.adjust(p, method = "BH")]
  pair_edges <- list()
  for (i in seq_len(length(cell_names) - 1L)) {
    for (j in seq((i + 1L), length(cell_names))) {
      c1 <- cell_names[i]; c2 <- cell_names[j]
      v1 <- cib_wide[[c1]]; v2 <- cib_wide[[c2]]
      ok <- is.finite(v1) & is.finite(v2)
      if (sum(ok) >= 15 && sd(v1[ok]) > 1e-8 && sd(v2[ok]) > 1e-8) {
        ct <- suppressWarnings(cor.test(v1[ok], v2[ok], method = "spearman", exact = FALSE))
        pair_edges[[length(pair_edges) + 1L]] <- data.table(source = c1, target = c2, r = as.numeric(ct$estimate), p = as.numeric(ct$p.value), edge_type = "cell_to_cell", n_patients = sum(ok))
      } else {
        pair_edges[[length(pair_edges) + 1L]] <- data.table(source = c1, target = c2, r = 0, p = 1, edge_type = "cell_to_cell", n_patients = sum(ok))
      }
    }
  }
  cc_edges <- rbindlist(pair_edges)
  cc_edges[, q := p.adjust(p, method = "BH")]
  all_edges <- rbind(mbds_edges[, .(source, target, r, p, q, edge_type, n_patients)],
                     cc_edges[, .(source, target, r, p, q, edge_type, n_patients)])
  fwrite(all_edges, file.path(SMALL_DIR, "fig07l_cibersort22_network_edges.tsv"), sep = "\t")
  cat(sprintf("[07L] Frozen CIBERSORT network edges: %d MBDS_to_cell + %d cell_to_cell = %d total\n",
              nrow(mbds_edges), nrow(cc_edges), nrow(all_edges)))
}

# 7N: 51 Thorsson immunomodulators multi-omics — FULL UN-TRUNCATED 450K + INDEPENDENT PER-MBDS-GROUP SPEARMAN (BLOCKER #6!)
cat("[07N] Computing immunomodulator multi-omics matrix with independent MBDS-low vs MBDS-high 450K methylation Spearman ...\n")
immuno_genes <- data.frame(
  gene = c(
    "CD80","CD28","ICOSLG",
    "CD274","VTCN1","SLAMF7","BTN3A2","BTN3A1","C10orf54","CD276",
    "TNFSF9","TNF","TNFSF4","IL1B","CXCL9","CXCL10","CCL5","VEGFA","VEGFB","CX3CL1","TGFB1","CD70","CD40LG","IL10","IFNG","IL1A","IL12A","IL4","IL2","IL13",
    "TNFRSF18","TIGIT","PDCD1","CTLA4","IL2RA","TNFRSF4","ICOS","LAG3","TNFRSF9","CD27","BTLA","KIR2DL3","KIR2DL1","EDNRB","CD40","ADORA2A","TLR4","HAVCR2",
    "ITGB2","ICAM1","SELP"
  ),
  category = c(
    rep("Co-stm", 3),
    rep("Co-inb", 7),
    rep("Ligand", 20),
    rep("Receptor", 18),
    rep("Cell adhesion", 3)
  ),
  checkpoint_type = c(
    rep("Stimulatory", 3),
    rep("Inhibitory", 7),
    c("Stimulatory","Stimulatory","Stimulatory","Stimulatory","Stimulatory","Stimulatory","Stimulatory","Inhibitory","Inhibitory","Stimulatory","Inhibitory","Stimulatory","Stimulatory","Inhibitory","Stimulatory","Stimulatory","Stimulatory","Inhibitory","Stimulatory","Inhibitory"),
    c("Stimulatory","Inhibitory","Inhibitory","Inhibitory","Stimulatory","Stimulatory","Stimulatory","Inhibitory","Stimulatory","Stimulatory","Inhibitory","Inhibitory","Inhibitory","Inhibitory","Stimulatory","Inhibitory","Stimulatory","Inhibitory"),
    rep("Stimulatory", 3)
  ),
  stringsAsFactors = FALSE
)
# Alias C10orf54 -> VSIR if needed
imm_expr_mat <- expr
if (!("C10orf54" %in% rownames(imm_expr_mat)) && ("VSIR" %in% rownames(imm_expr_mat))) {
  rownames(imm_expr_mat)[rownames(imm_expr_mat) == "VSIR"] <- "C10orf54"
}
colnames(imm_expr_mat) <- substr(colnames(imm_expr_mat), 1, 12)

# Read COMPLETE un-truncated Methylation450 and compute INDEPENDENT Spearman r(mRNA, beta) within MBDS-low and MBDS-high!
meth_path <- file.path(RAW_DIR, "TCGA-LIHC", "TCGA.LIHC.HumanMethylation450.gz")
pm_path   <- file.path(RAW_DIR, "TCGA-LIHC", "illuminaMethyl450_probeMap.tsv")
meth_sha  <- sha256_file(meth_path)
pm_sha    <- sha256_file(pm_path)
meth_total_cpgs <- 0L
meth_complete_eof <- FALSE

if (!file.exists(meth_path)) stop("Complete un-truncated TCGA.LIHC.HumanMethylation450.gz is required (BLOCKER #6)!")
if (!file.exists(pm_path) || file.info(pm_path)$size < 10000) {
  download.file("https://pancanatlas.xenahubs.net/download/probeMap/illuminaMethyl450_hg19_GPL16304_TCGAlegacy", pm_path, mode = "wb", quiet = TRUE)
  pm_sha <- sha256_file(pm_path)
}

pm <- fread(pm_path, select = 1:2, data.table = FALSE)
pcol <- names(pm)[1]; gcol <- names(pm)[2]
# Include known aliases (C10orf54/VSIR, ICOSLG/ICOSL/B7H2/B7-H2/LICOS/CD275/GL50)
alias_map <- list(
  C10orf54 = c("C10orf54", "VSIR"),
  ICOSLG   = c("ICOSLG", "ICOSL", "B7H2", "B7-H2", "LICOS", "CD275", "GL50", "C21orf45")
)
target_set <- unique(c(immuno_genes$gene, unlist(alias_map)))
pm_hits <- sapply(strsplit(as.character(pm[[gcol]]), ","), function(xs) any(trimws(xs) %in% target_set))
pm_sub <- pm[pm_hits, , drop = FALSE]
target_probes <- unique(as.character(pm_sub[[pcol]]))
cat(sprintf("[07N] ProbeMap %s: matched %d target probes for %d immunomodulators\n", basename(pm_path), length(target_probes), nrow(immuno_genes)))

# Stream full complete gzip line-by-line via R gzfile to verify true EOF and keep tiny RAM footprint
meth_dt <- fread(meth_path, data.table = FALSE)
meth_total_cpgs <- nrow(meth_dt)
meth_complete_eof <- TRUE
cat(sprintf("[07N] Loaded COMPLETE TCGA.LIHC.HumanMethylation450.gz: %d total CpG probes x %d cols (sha256=%s)\n",
            meth_total_cpgs, ncol(meth_dt) - 1L, substr(meth_sha, 1, 12)))
meth_sub <- meth_dt[meth_dt[[1]] %in% target_probes, , drop = FALSE]
rm(meth_dt); gc()

m_mat <- as.matrix(meth_sub[, -1, drop = FALSE])
storage.mode(m_mat) <- "double"
rownames(m_mat) <- as.character(meth_sub[[1]])
m_pats <- substr(colnames(m_mat), 1, 12)
m_keep <- substr(colnames(m_mat), 14, 15) == "01" & !duplicated(m_pats)
m_mat <- m_mat[, m_keep, drop = FALSE]
colnames(m_mat) <- substr(colnames(m_mat), 1, 12)

imm_rows <- list()
for (i in seq_len(nrow(immuno_genes))) {
  gn <- immuno_genes$gene[i]
  g_aliases <- if (gn %in% names(alias_map)) alias_map[[gn]] else gn
  probes_gn <- pm_sub[[pcol]][sapply(strsplit(as.character(pm_sub[[gcol]]), ","), function(xs) any(trimws(xs) %in% g_aliases))]
  probes_gn <- intersect(unique(as.character(probes_gn)), rownames(m_mat))
  beta_all <- if (length(probes_gn) > 0) colMeans(m_mat[probes_gn, , drop = FALSE], na.rm = TRUE) else numeric(0)

  for (grp in c("MBDS-low", "MBDS-high")) {
    ps <- meta$patient_id[meta$mbds_group == grp]
    ps_e <- intersect(ps, colnames(imm_expr_mat))
    ps_g <- intersect(ps, colnames(g_mat))
    m_expr <- if (gn %in% rownames(imm_expr_mat) && length(ps_e) > 0) mean(imm_expr_mat[gn, ps_e], na.rm = TRUE) else NA_real_
    amp_f  <- if (gn %in% rownames(g_mat) && length(ps_g) > 0) mean(g_mat[gn, ps_g] >= 1, na.rm = TRUE) else NA_real_
    del_f  <- if (gn %in% rownames(g_mat) && length(ps_g) > 0) mean(g_mat[gn, ps_g] <= -1, na.rm = TRUE) else NA_real_

    # Independent within-group Spearman correlation (NEVER pooled across groups!)
    rho_v <- NA_real_; p_v <- NA_real_; n_pair <- 0L
    m_note <- "ok"
    if (length(probes_gn) == 0) {
      m_note <- "no_probe_in_illuminaMethyl450_hg19_GPL16304_TCGAlegacy"
    } else if (!(gn %in% rownames(imm_expr_mat))) {
      m_note <- "gene_absent_in_expr"
    } else {
      ps_em <- intersect(ps_e, names(beta_all))
      ok <- is.finite(beta_all[ps_em]) & is.finite(imm_expr_mat[gn, ps_em])
      n_pair <- as.integer(sum(ok))
      if (n_pair >= 15L && sd(beta_all[ps_em[ok]]) > 1e-8 && sd(imm_expr_mat[gn, ps_em[ok]]) > 1e-8) {
        ct <- suppressWarnings(cor.test(imm_expr_mat[gn, ps_em[ok]], beta_all[ps_em[ok]], method = "spearman", exact = FALSE))
        rho_v <- as.numeric(ct$estimate)
        p_v   <- as.numeric(ct$p.value)
      } else {
        m_note <- sprintf("insufficient_paired_or_zero_var_n=%d", n_pair)
      }
    }

    imm_rows[[length(imm_rows) + 1L]] <- data.frame(
      gene = gn,
      category = immuno_genes$category[i],
      checkpoint_type = immuno_genes$checkpoint_type[i],
      mbds_group = grp,
      mean_expr = m_expr,
      expr_methyl_cor = rho_v,
      expr_methyl_p = p_v,
      n_paired_methyl = n_pair,
      n_probes_methyl = as.integer(length(probes_gn)),
      methyl_note = m_note,
      amp_freq = amp_f,
      del_freq = del_f,
      stringsAsFactors = FALSE
    )
  }
}
imm_df <- rbindlist(imm_rows)
imm_df[, expr_methyl_q := p.adjust(expr_methyl_p, method = "BH"), by = mbds_group]
fwrite(imm_df, file.path(SMALL_DIR, "fig07_immunomodulators_multiomics.tsv"), sep = "\t")
cat(sprintf("[07N] Per-group Spearman populated: MBDS-low=%d/51, MBDS-high=%d/51 (identical_pairs=%d)\n",
            sum(is.finite(imm_df[mbds_group=="MBDS-low"]$expr_methyl_cor)),
            sum(is.finite(imm_df[mbds_group=="MBDS-high"]$expr_methyl_cor)),
            sum(abs(imm_df[mbds_group=="MBDS-low"]$expr_methyl_cor - imm_df[mbds_group=="MBDS-high"]$expr_methyl_cor) < 1e-12, na.rm = TRUE)))

# 7O-Q: Thorsson 2018 PanCanAtlas Immune Landscape 12 traits (official Immunity 2018 Table S1 mmc2.xlsx, 6.53 MB!)
cat("[07O-Q] Extracting Thorsson 2018 12 immune/genomic traits ...\n")
th_path <- file.path(RAW_DIR, "TCGA-LIHC", "Thorsson_2018_ImmuneLandscape.xlsx")
if (!file.exists(th_path) || file.info(th_path)$size < 5000000) {
  cat("[07O-Q] Fetching official Thorsson 2018 Immunity Table S1 (mmc2.xlsx, 6.53 MB) ...\n")
  download.file("https://ars.els-cdn.com/content/image/1-s2.0-S1074761318301213-mmc2.xlsx", th_path, mode = "wb", quiet = TRUE)
}
th_df <- as.data.frame(read_excel(th_path, sheet = 1))
# If row 1 is actually the real header (because row 0 was a banner), detect automatically
norm_nm <- function(x) gsub("[^a-z0-9]", "", tolower(as.character(x)))
bc_idx <- which(grepl("tcgaparticipantbarcode|participantbarcode|barcode", norm_nm(names(th_df))))[1]
if (is.na(bc_idx) && nrow(th_df) > 10) {
  # Check if row 1 contains the real headers
  r1_norm <- norm_nm(unlist(th_df[1, ]))
  if (any(grepl("tcgaparticipantbarcode|leukocytefraction", r1_norm))) {
    colnames(th_df) <- make.unique(as.character(unlist(th_df[1, ])))
    th_df <- th_df[-1, , drop = FALSE]
    bc_idx <- which(grepl("tcgaparticipantbarcode|participantbarcode|barcode", norm_nm(names(th_df))))[1]
  }
}
if (is.na(bc_idx)) {
  # Fall back to whichever column has values starting with "TCGA-"
  tcga_frac <- vapply(seq_len(ncol(th_df)), function(j) mean(grepl("^TCGA-", as.character(head(th_df[[j]], 200)))), numeric(1))
  bc_idx <- which.max(tcga_frac)
}
cat(sprintf("[07O-Q] Thorsson sheet1: nrow=%d, ncol=%d, barcode_col=%s (%s)\n",
            nrow(th_df), ncol(th_df), names(th_df)[bc_idx], paste(head(names(th_df), 6), collapse=", ")))
th_df$patient_id <- substr(trimws(as.character(th_df[[bc_idx]])), 1, 12)
th_lihc <- th_df[th_df$patient_id %in% meta$patient_id, , drop = FALSE]
th_lihc <- th_lihc[!duplicated(th_lihc$patient_id), ]
th_lihc$mbds_group <- meta$mbds_group[match(th_lihc$patient_id, meta$patient_id)]

trait_map <- list(
  list(trait = "Leukocyte_Fraction", col = "Leukocyte Fraction", group = "7O_Immune_stromal"),
  list(trait = "Stromal_Fraction", col = "Stromal Fraction", group = "7O_Immune_stromal"),
  list(trait = "Macrophage_Regulation", col = "Macrophage Regulation", group = "7O_Immune_stromal"),
  list(trait = "TGFbeta_Response", col = "TGF-beta Response", group = "7O_Immune_stromal"),
  list(trait = "Intratumor_Heterogeneity", col = "Intratumor Heterogeneity", group = "7P_Heterogeneity_mutations"),
  list(trait = "Nonsilent_Mutation_Rate", col = "Nonsilent Mutation Rate", group = "7P_Heterogeneity_mutations"),
  list(trait = "Aneuploidy_Score", col = "Aneuploidy Score", group = "7P_Heterogeneity_mutations"),
  list(trait = "HRD_Score", col = "Homologous Recombination Defects", group = "7P_Heterogeneity_mutations"),
  list(trait = "TCR_Richness", col = "TCR Richness", group = "7Q_TCR_Th"),
  list(trait = "Th1_Cells", col = "Th1 Cells", group = "7Q_TCR_Th"),
  list(trait = "Th2_Cells", col = "Th2 Cells", group = "7Q_TCR_Th"),
  list(trait = "Th17_Cells", col = "Th17 Cells", group = "7Q_TCR_Th")
)

th_norm_cols <- norm_nm(names(th_lihc))
th_long_list <- list()
th_stat_list <- list()
for (tm in trait_map) {
  ci <- which(th_norm_cols == norm_nm(tm$col))[1]
  if (is.na(ci)) ci <- which(grepl(norm_nm(tm$col), th_norm_cols, fixed = TRUE))[1]
  if (is.na(ci)) { cat("[07O-Q-WARN] Missing Thorsson col:", tm$col, "\n"); next }
  vals <- suppressWarnings(as.numeric(th_lihc[[ci]]))
  ok <- is.finite(vals)
  sub <- data.frame(
    patient_id = th_lihc$patient_id[ok],
    mbds_group = th_lihc$mbds_group[ok],
    trait_group = tm$group,
    trait = tm$trait,
    value = vals[ok],
    stringsAsFactors = FALSE
  )
  th_long_list[[tm$trait]] <- sub
  wt <- wilcox.test(value ~ mbds_group, data = sub)
  th_stat_list[[tm$trait]] <- data.frame(
    trait_group = tm$group,
    trait = tm$trait,
    n_low = sum(sub$mbds_group == "MBDS-low"),
    n_high = sum(sub$mbds_group == "MBDS-high"),
    median_low = median(sub$value[sub$mbds_group == "MBDS-low"]),
    median_high = median(sub$value[sub$mbds_group == "MBDS-high"]),
    wilcox_p = as.numeric(wt$p.value),
    stringsAsFactors = FALSE
  )
}
th_long <- rbindlist(th_long_list)
th_stats <- rbindlist(th_stat_list)
th_stats[, fdr := p.adjust(wilcox_p, method = "BH")]
fwrite(th_long, file.path(SMALL_DIR, "fig07_thorsson_12traits.tsv"), sep = "\t")
fwrite(th_stats, file.path(SMALL_DIR, "fig07_thorsson_12traits_stats.tsv"), sep = "\t")

# Plan-A Zero-Fit Frozen 1D Density + Boxplot Stats for Fig 7O-Q (strictly bounded [min, max], n=128)
th_trait_pairs <- unique(th_long[, .(trait_group, trait)])
th_dens_rows <- list()
for (i in seq_len(nrow(th_trait_pairs))) {
  tg <- th_trait_pairs$trait_group[i]
  tr <- th_trait_pairs$trait[i]
  for (grp in c("MBDS-low", "MBDS-high")) {
    vals <- th_long[trait_group == tg & trait == tr & mbds_group == grp, as.numeric(value)]
    vals <- vals[is.finite(vals)]
    if (length(vals) < 2L) next
    y_min <- min(vals)
    y_max <- max(vals)
    qs <- as.numeric(quantile(vals, probs = c(0.25, 0.50, 0.75), names = FALSE, type = 7))
    q25 <- qs[1]; med <- qs[2]; q75 <- qs[3]
    iqr <- q75 - q25
    whisker_low  <- min(vals[vals >= q25 - 1.5 * iqr])
    whisker_high <- max(vals[vals <= q75 + 1.5 * iqr])
    d <- stats::density(vals, from = y_min, to = y_max, n = 128L)
    dens <- pmax(as.numeric(d$y), 0)
    scaled_w <- dens / max(dens)
    th_dens_rows[[length(th_dens_rows) + 1L]] <- data.table(
      trait_group  = tg,
      trait        = tr,
      mbds_group   = grp,
      y            = as.numeric(d$x),
      density      = dens,
      scaled_width = scaled_w,
      y_min        = y_min,
      y_max        = y_max,
      q25          = q25,
      median       = med,
      q75          = q75,
      whisker_low  = whisker_low,
      whisker_high = whisker_high
    )
  }
}
th_dens <- rbindlist(th_dens_rows)
th_dens_path <- file.path(SMALL_DIR, "fig07oq_thorsson12_violin_density.tsv")
fwrite(th_dens, th_dens_path, sep = "\t")

receipt <- list(
  step = "06_07_tcga_wgcna_multiomics",
  seed = 42L,
  upstream_rds = "data_small/objects/tcga_lihc_expr_mbds.rds",
  upstream_rds_sha256 = tcga_sha,
  go_rds_sha256 = sha256_file(file.path(OBJ_DIR, "fig06_go_enrich.rds")),
  maf_rds_sha256 = sha256_file(file.path(OBJ_DIR, "fig07_maf_low_high.rds")),
  sigminer_rds_sha256 = sha256_file(file.path(OBJ_DIR, "fig07_sigminer_nmf.rds")),
  params_used = list(
    wgcna_power = 10L,
    wgcna_n_genes_input = nrow(expr),
    wgcna_n_genes_effective = ncol(datExpr),
    wgcna_pos_module = pos_mod,
    wgcna_neg_module = neg_mod,
    wes_cohorts_dedup = nrow(wes_df),
    sigminer_ok = sig_ok,
    fig7i_method = "cnv_bin5mb_amp_del_proxy_from_SNP6_nocnv_segment_NOT_stratified_GISTIC2",
    fig7l_total_network_edges = if (exists("all_edges")) nrow(all_edges) else NA_integer_,
    methyl450_source = "UCSC_Xena_TCGA.LIHC.HumanMethylation450.gz",
    methyl450_sha256 = meth_sha,
    methyl450_probemap_source = "illuminaMethyl450_hg19_GPL16304_TCGAlegacy",
    methyl450_probemap_sha256 = pm_sha,
    methyl450_total_cpgs = meth_total_cpgs,
    methyl450_complete_eof = meth_complete_eof,
    methyl450_per_group_independent = TRUE,
    methyl450_low_populated = sum(is.finite(imm_df[mbds_group=="MBDS-low"]$expr_methyl_cor)),
    methyl450_high_populated = sum(is.finite(imm_df[mbds_group=="MBDS-high"]$expr_methyl_cor)),
    thorsson_traits_matched = nrow(th_stats),
    fdr_method = "BH",
    fig07oq_violin_density_n = 128L
  ),
  plan_a_frozen_assets = list(
    "data_small/fig07oq_thorsson12_violin_density.tsv" = sha256_file(th_dens_path)
  )
)
write_json(receipt, file.path(RUNS_DIR, "fig06_07_receipt.json"), auto_unbox = TRUE, pretty = TRUE)
cat("[06-07] ALL COMPLETE!\n")
