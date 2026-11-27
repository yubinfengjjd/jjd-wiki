#!/usr/bin/env Rscript
## ============================================================================
## pmc13788201 · Step 05c — Export native clusterProfiler::GSEA gseaResult S4
## object for Fig. 3O (GseaVis::gseaNb() direct consumption)
##
## Reuses frozen data_small/fig03/fig03_spp1_deg_rank.tsv with identical
## ranking metric (logFC * -log10(max(pval, .Machine$double.xmin))), MSigDB
## Hallmark (collection = "H"), minGSSize = 5, maxGSSize = 500, and seed = 42
## as src/05_myeloid_subtyping_polarization.R, without modifying any frozen TSV.
## ============================================================================

.rwiki_libs <- strsplit(Sys.getenv("RWIKI_R_LIBS", ""), .Platform$path.sep, fixed = TRUE)[[1]]
.rwiki_libs <- .rwiki_libs[nzchar(.rwiki_libs)]
if (length(.rwiki_libs) > 0L) .libPaths(c(.rwiki_libs, .libPaths()))
set.seed(42)

suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(msigdbr)
  library(clusterProfiler)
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
FIG3 <- file.path(PROJ, "data_small", "fig03")
RUNS <- file.path(PROJ, "runs")
dir.create(FIG3, recursive = TRUE, showWarnings = FALSE)
dir.create(RUNS, recursive = TRUE, showWarnings = FALSE)

msg <- function(...) message(sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)))

deg_path <- file.path(FIG3, "fig03_spp1_deg_rank.tsv")
ref_path <- file.path(FIG3, "fig03_spp1_gsea_hallmark.tsv")
stopifnot(file.exists(deg_path), file.exists(ref_path))

spp <- as.data.frame(data.table::fread(deg_path))
stats <- spp$logFC * -log10(pmax(spp$pval, .Machine$double.xmin))
names(stats) <- as.character(spp$feature)
stats <- stats[is.finite(stats)]
stats <- stats[order(-stats)]
msg("Loaded ranked geneList: %d finite genes (top=%s %.2f, bottom=%s %.2f)",
    length(stats), names(stats)[1], stats[1], names(stats)[length(stats)], stats[length(stats)])

hmark <- tryCatch(
  msigdbr::msigdbr(species = "Homo sapiens", collection = "H"),
  error = function(e) msigdbr::msigdbr(species = "Homo sapiens", category = "H")
)
gcol <- if ("gene_symbol" %in% names(hmark)) "gene_symbol" else "human_gene_symbol"
t2g <- unique(data.frame(
  term = as.character(hmark$gs_name),
  gene = as.character(hmark[[gcol]]),
  stringsAsFactors = FALSE
))
msg("MSigDB Hallmark TERM2GENE: %d rows across %d pathways", nrow(t2g), length(unique(t2g$term)))

set.seed(42)
gsea_obj <- clusterProfiler::GSEA(
  geneList = stats,
  TERM2GENE = t2g,
  pvalueCutoff = 1,
  pAdjustMethod = "BH",
  minGSSize = 5,
  maxGSSize = 500,
  eps = 1e-10,
  by = "fgsea",
  seed = TRUE,
  verbose = FALSE
)
stopifnot(methods::is(gsea_obj, "gseaResult"))

out_rds <- file.path(FIG3, "fig03_spp1_gsea_obj.rds")
saveRDS(gsea_obj, out_rds)
msg("Saved %s (%d pathways, %.1f KB)", basename(out_rds), nrow(gsea_obj@result), file.info(out_rds)$size / 1024)

## Reconcile row-by-row against frozen fig03_spp1_gsea_hallmark.tsv
ref <- as.data.frame(data.table::fread(ref_path))
res <- as.data.frame(gsea_obj@result)
mm <- merge(ref, res, by.x = "pathway", by.y = "ID", suffixes = c("_tsv", "_obj"))
stopifnot(nrow(mm) == nrow(ref), nrow(mm) == nrow(res))

diff_es   <- abs(mm$ES - mm$enrichmentScore)
diff_nes  <- abs(mm$NES_tsv - mm$NES_obj)
diff_pval <- abs(mm$pval - mm$pvalue)
diff_padj <- abs(mm$padj - mm$p.adjust)
sign_agree <- all(sign(mm$NES_tsv) == sign(mm$NES_obj))
le_tsv_norm <- gsub(";", "/", as.character(mm$leadingEdge), fixed = TRUE)
le_exact <- mean(le_tsv_norm == as.character(mm$core_enrichment))
nes_rho <- suppressWarnings(stats::cor(mm$NES_tsv, mm$NES_obj, method = "spearman"))
padj_rho <- suppressWarnings(stats::cor(mm$padj, mm$p.adjust, method = "spearman"))

GSEA4 <- c(
  "HALLMARK_TNFA_SIGNALING_VIA_NFKB",
  "HALLMARK_HYPOXIA",
  "HALLMARK_EPITHELIAL_MESENCHYMAL_TRANSITION",
  "HALLMARK_KRAS_SIGNALING_UP"
)
key4 <- mm[match(GSEA4, mm$pathway), c("pathway", "ES", "enrichmentScore", "NES_tsv", "NES_obj", "pval", "pvalue", "padj", "p.adjust")]
msg("Reconciliation across %d pathways: max|dES|=%.3e, max|dNES|=%.3e, max|dpval|=%.3e, max|dpadj|=%.3e, sign_agree=%s, leadingEdge_exact=%.1f%%, Spearman_NES=%.6f",
    nrow(mm), max(diff_es), max(diff_nes), max(diff_pval), max(diff_padj),
    as.character(sign_agree), 100 * le_exact, nes_rho)

receipt <- list(
  step = "05c_export_gsea_obj",
  generated_at = as.character(Sys.time()),
  runtime_minutes = as.numeric(difftime(Sys.time(), T0, units = "mins")),
  seed = 42L,
  engine = paste0("clusterProfiler ", as.character(packageVersion("clusterProfiler")), "::GSEA(by='fgsea', eps=1e-10)"),
  n_genes_ranked = length(stats),
  n_pathways = nrow(res),
  rds_bytes = as.integer(file.info(out_rds)$size),
  reconciliation_vs_frozen_tsv = list(
    n_matched_pathways = nrow(mm),
    max_abs_diff_ES = max(diff_es),
    max_abs_diff_NES = max(diff_nes),
    max_abs_diff_pval = max(diff_pval),
    max_abs_diff_padj = max(diff_padj),
    all_nes_directions_identical = sign_agree,
    leading_edge_exact_match_rate = le_exact,
    spearman_NES = nes_rho,
    spearman_padj = padj_rho,
    key4_fig3o = key4
  ),
  outputs = c("data_small/fig03/fig03_spp1_gsea_obj.rds")
)
jsonlite::write_json(receipt, file.path(RUNS, "step05c_gsea_obj_receipt.json"),
                     auto_unbox = TRUE, pretty = TRUE)
msg("done -> runs/step05c_gsea_obj_receipt.json")
