#!/usr/bin/env Rscript
parse_args <- function(a) {
  o <- list(); i <- 1L
  while (i <= length(a)) {
    if (startsWith(a[i], "--") && i < length(a)) {
      o[[substring(a[i], 3L)]] <- a[i + 1L]; i <- i + 2L
    } else i <- i + 1L
  }
  o
}
expect_error <- function(expected, expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  if (!grepl(expected, conditionMessage(err), fixed = TRUE)) stop(err)
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "hdwgcna_metacell_network.R"))
suppressPackageStartupMessages(library(SeuratObject))

# SeuratObject::pbmc_small is the packaged downsampled public 10x PBMC object
# (80 cells x 230 genes). It is used here only as a small real-data interface
# verification fixture, not as evidence for biological module robustness.
# Keep the large WGCNA TOM side effect in the isolated working directory rather
# than the portable output table set; it is checked for existence but not treated
# as a plot-ready verification artifact.
tom_dir <- file.path(getwd(), "tom")
res <- run_hdwgcna_metacell_network(
  pbmc_small,
  group_by = "letter.idents",
  network_group_by = "letter.idents",
  network_group_name = "A",
  tom_outdir = tom_dir,
  wgcna_name = "verify",
  tom_name = "verify",
  fraction = 0.05,
  k = 5L,
  max_shared = 3L,
  min_cells = 10L,
  powers = c(2L, 4L, 6L),
  soft_power = 2L,
  min_module_size = 10L,
  deep_split = 2L,
  n_hubs = 3L,
  seed = 385L
)

pu <- res$params_used
stopifnot(identical(pu$network_type, "signed"), identical(pu$tom_type, "signed"),
          identical(pu$soft_power_cor_fnc, "bicor"), identical(pu$network_cor_type, "pearson"),
          isTRUE(pu$kme_sparse), identical(pu$kme_cor_fnc, "corSparse"), identical(pu$kme_cor_type, "pearson"))
for (kind in c("unsigned", "signed hybrid", "sig")) {
  expect_error("network_type must be exactly signed", run_hdwgcna_metacell_network(
    pbmc_small, "letter.idents", "letter.idents", "A", tempfile(), soft_power = 2L, network_type = kind))
}
kme_cols <- grep("^kME_", colnames(res$modules), value = TRUE)
stopifnot(
  nrow(res$power_table) == 3L,
  any(res$power_table$selected_soft_power),
  nrow(res$modules) == pu$n_network_genes,
  length(kme_cols) >= 2L,
  all(is.finite(as.matrix(res$modules[, kme_cols, drop = FALSE]))),
  nrow(res$hub_genes) >= 4L,
  nrow(res$gene_tree_order) == nrow(res$modules),
  all(res$gene_tree_order$gene_name %in% res$modules$gene_name),
  file.exists(file.path(tom_dir, "verify_TOM.rda")),
  identical(pu$seed, 385L),
  nzchar(pu$hdwgcna_version),
  nzchar(pu$wgcna_version),
  nzchar(pu$estimator)
)

# Negative guards: missing network grouping, absent group label, NA metadata,
# invalid scanned power, and underrepresented group rejection.
expect_error("network_group_by must be included", run_hdwgcna_metacell_network(
  pbmc_small, group_by = "letter.idents", network_group_by = "groups", network_group_name = "g1",
  tom_outdir = tempfile(), powers = c(2, 4), soft_power = 2, min_cells = 10, min_module_size = 10
))
expect_error("ABSENT is absent", run_hdwgcna_metacell_network(
  pbmc_small, group_by = "letter.idents", network_group_by = "letter.idents", network_group_name = "ABSENT",
  tom_outdir = tempfile(), powers = c(2, 4), soft_power = 2, min_cells = 10, min_module_size = 10
))
obj_na <- pbmc_small
obj_na@meta.data$letter.idents[1] <- NA
expect_error("contains NA or empty", run_hdwgcna_metacell_network(
  obj_na, group_by = "letter.idents", network_group_by = "letter.idents", network_group_name = "A",
  tom_outdir = tempfile(), powers = c(2, 4), soft_power = 2, min_cells = 10, min_module_size = 10
))
expect_error("soft_power must be one of", run_hdwgcna_metacell_network(
  pbmc_small, group_by = "letter.idents", network_group_by = "letter.idents", network_group_name = "A",
  tom_outdir = tempfile(), powers = c(2, 4), soft_power = 3, min_cells = 10, min_module_size = 10
))
expect_error("underrepresented group", run_hdwgcna_metacell_network(
  pbmc_small, group_by = "letter.idents", network_group_by = "letter.idents", network_group_name = "A",
  tom_outdir = tempfile(), powers = c(2, 4), soft_power = 2, min_cells = 60, min_module_size = 10
))

utils::write.csv(res$power_table, file.path(args$out, "soft_power_table.csv"), row.names = FALSE)
utils::write.csv(res$modules, file.path(args$out, "module_assignments.csv"), row.names = FALSE)
utils::write.csv(res$hub_genes, file.path(args$out, "hub_genes.csv"), row.names = FALSE)
utils::write.csv(res$gene_tree_order, file.path(args$out, "gene_tree_order.csv"), row.names = FALSE)
utils::write.csv(res$module_sizes, file.path(args$out, "module_sizes.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
}

n_non_grey <- sum(res$modules$module != "grey")
checks_payload <- list(
  scope = "Real SeuratObject pbmc_small public 10x PBMC interface fixture (80 cells x 230 genes); verified hdWGCNA metacell construction, explicit scanned soft power, signed network modules, kME hub export, dendrogram order, TOM side-effect containment, and negative metadata/grouping guards. Small fixture validates the interface only, not biological module robustness.",
  checks = c(
    sprintf("power_rows=%d, genes=%d, metacells=%d", nrow(res$power_table), pu$n_network_genes, pu$n_metacells_network),
    sprintf("modules=%d, non_grey_genes=%d, hubs=%d", length(unique(res$modules$module)), n_non_grey, nrow(res$hub_genes)),
    sprintf("gene_tree_rows=%d, tom_exists=%s", nrow(res$gene_tree_order), file.exists(file.path(tom_dir, "verify_TOM.rda"))),
    "missing_group_absent_label_na_metadata_unscanned_power_underrepresented_rejected=true",
    "signed_only=true,scan=bicor,network=pearson,sparse_kME=corSparse/pearson",
    "params_used_with_versions_complete=true"
  ),
  environment = list(r_version = R.version.string)
)
jsonlite::write_json(checks_payload, file.path(args$out, "checks.json"), auto_unbox = TRUE, pretty = TRUE, digits = 15)
