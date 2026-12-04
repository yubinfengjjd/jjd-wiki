# Native scMetabolism (VISION engine) single-cell KEGG/REACTOME metabolic activity scoring.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 7B). Uses mc.cores=1 & pool=FALSE for cross-platform safety.
# Three-layer governance compliant: strict database match.arg (rejects typos), production default
# min_signature_genes=5L (tests override explicitly), dimname/finite/non-negative guards, and params_used receipt.

run_scmetabolism_vision <- function(
    counts_mat,
    database = "KEGG",
    min_signature_genes = 5L,
    min_cells_per_gene = 3L) {
  if (!requireNamespace("scMetabolism", quietly = TRUE)) stop("Missing required R package: scMetabolism")
  if (!requireNamespace("VISION", quietly = TRUE)) stop("Missing required R package: VISION")
  if (!is.character(database) || length(database) != 1L || is.na(database)) {
    stop("database must be a single character string ('KEGG' or 'REACTOME')")
  }
  database <- match.arg(toupper(trimws(database)), c("KEGG", "REACTOME"))
  if (!is.numeric(min_signature_genes) || length(min_signature_genes) != 1L || !is.finite(min_signature_genes) ||
      min_signature_genes < 1 || min_signature_genes != floor(min_signature_genes)) {
    stop("min_signature_genes must be a positive integer")
  }
  if (!is.numeric(min_cells_per_gene) || length(min_cells_per_gene) != 1L || !is.finite(min_cells_per_gene) ||
      min_cells_per_gene < 1 || min_cells_per_gene != floor(min_cells_per_gene)) {
    stop("min_cells_per_gene must be a positive integer")
  }

  old_mc <- getOption("mc.cores")
  on.exit(options(mc.cores = old_mc), add = TRUE)
  options(mc.cores = 1L)

  mat <- as.matrix(counts_mat)
  if (!is.numeric(mat) || nrow(mat) < 2L || ncol(mat) < 2L) {
    stop("counts_mat must be a numeric matrix with >= 2 genes and >= 2 cells")
  }
  storage.mode(mat) <- "double"
  if (any(!is.finite(mat))) stop("counts_mat contains non-finite values (NA/NaN/Inf)")
  if (any(mat < 0)) stop("counts_mat contains negative count values")

  rn <- rownames(mat)
  cn <- colnames(mat)
  if (is.null(rn) || anyNA(rn) || any(!nzchar(trimws(rn))) || anyDuplicated(rn) > 0L) {
    stop("counts_mat must have unique non-empty gene rownames")
  }
  if (is.null(cn) || anyNA(cn) || any(!nzchar(trimws(cn))) || anyDuplicated(cn) > 0L) {
    stop("counts_mat must have unique non-empty cell colnames")
  }

  n_genes_input <- nrow(mat)
  cpm <- t(t(mat) / pmax(colSums(mat), 1) * 1e6)
  cpm <- cpm[rowSums(cpm > 0) >= as.integer(min_cells_per_gene), , drop = FALSE]
  if (nrow(cpm) < as.integer(min_signature_genes)) {
    stop(sprintf(
      "Too few genes (%d) passed min_cells_per_gene=%d for min_signature_genes=%d",
      nrow(cpm), as.integer(min_cells_per_gene), as.integer(min_signature_genes)
    ))
  }

  gmt_file <- if (identical(database, "REACTOME")) {
    system.file("data", "REACTOME_metabolism.gmt", package = "scMetabolism")
  } else {
    system.file("data", "KEGG_metabolism_nc.gmt", package = "scMetabolism")
  }
  if (!nzchar(gmt_file) || !file.exists(gmt_file)) {
    stop("Could not locate scMetabolism GMT file for database: ", database)
  }

  vis <- suppressWarnings(VISION::Vision(
    cpm,
    signatures = gmt_file,
    min_signature_genes = as.integer(min_signature_genes),
    pool = FALSE
  ))
  vis <- suppressWarnings(VISION::calcSignatureScores(vis))
  sc <- vis@SigScores
  if (is.null(sc) || ncol(sc) == 0L) {
    stop("VISION returned 0 scored metabolic signatures")
  }
  sc <- sc[cn, sort(colnames(sc)), drop = FALSE]
  out <- data.frame(cell_id = rownames(sc), sc, check.names = FALSE, stringsAsFactors = FALSE)
  rownames(out) <- NULL

  attr(out, "params_used") <- list(
    database = database,
    min_signature_genes = as.integer(min_signature_genes),
    min_cells_per_gene = as.integer(min_cells_per_gene),
    n_genes_input = as.integer(n_genes_input),
    n_genes_retained = nrow(cpm),
    n_cells = ncol(cpm),
    n_signatures_scored = ncol(sc),
    scmetabolism_version = as.character(utils::packageVersion("scMetabolism")),
    vision_version = as.character(utils::packageVersion("VISION")),
    estimator = sprintf("scMetabolism_VISION (%s; min_sig_genes=%d)", database, as.integer(min_signature_genes))
  )
  out
}
