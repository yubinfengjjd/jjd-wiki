# Native scMetabolism (VISION engine) single-cell KEGG/REACTOME metabolic activity scoring.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 7B). Uses mc.cores=1 & pool=FALSE for cross-platform safety.

run_scmetabolism_vision <- function(counts_mat, database = "KEGG", min_signature_genes = 2L) {
  if (!requireNamespace("scMetabolism", quietly = TRUE)) stop("Missing required R package: scMetabolism")
  if (!requireNamespace("VISION", quietly = TRUE)) stop("Missing required R package: VISION")
  old_mc <- getOption("mc.cores")
  on.exit(options(mc.cores = old_mc), add = TRUE)
  options(mc.cores = 1L)
  counts_mat <- as.matrix(counts_mat)
  cpm <- t(t(counts_mat) / pmax(colSums(counts_mat), 1) * 1e6)
  cpm <- cpm[rowSums(cpm > 0) >= 3L, , drop = FALSE]
  gmt_file <- if (toupper(database) == "REACTOME") {
    system.file("data", "REACTOME_metabolism.gmt", package = "scMetabolism")
  } else {
    system.file("data", "KEGG_metabolism_nc.gmt", package = "scMetabolism")
  }
  vis <- suppressWarnings(VISION::Vision(cpm, signatures = gmt_file, min_signature_genes = as.integer(min_signature_genes), pool = FALSE))
  vis <- suppressWarnings(VISION::calcSignatureScores(vis))
  sc <- vis@SigScores
  data.frame(cell_id = rownames(sc), sc, check.names = FALSE, stringsAsFactors = FALSE)
}
