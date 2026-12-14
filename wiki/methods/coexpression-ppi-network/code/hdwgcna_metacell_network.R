# hdWGCNA metacell co-expression network wrapper.
#
# Scope: construct hdWGCNA metacells inside caller-declared metadata groups,
# build one signed network for one explicitly selected network group, and return
# soft-power, module, kME/hub, and dendrogram artifacts with a complete
# params_used receipt. Metacells are technical aggregates of neighboring cells;
# they are not independent donor or patient replicates.

.hdw_validate_scalar_string <- function(x, name, allow_empty = FALSE) {
  if (!is.character(x) || length(x) != 1L || is.na(x) || (!allow_empty && !nzchar(trimws(x)))) {
    stop(sprintf("%s must be a single non-NA character value%s.", name, if (allow_empty) "" else " with non-empty trimmed text"))
  }
  if (x != trimws(x)) stop(sprintf("%s must not have leading or trailing whitespace.", name))
  x
}

.hdw_validate_int <- function(x, name, min_val = NULL, max_val = NULL) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x) || x != floor(x)) {
    stop(sprintf("%s must be a single finite integer value.", name))
  }
  x <- as.integer(x)
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %d.", name, as.integer(min_val)))
  if (!is.null(max_val) && x > max_val) stop(sprintf("%s must be <= %d.", name, as.integer(max_val)))
  x
}

.hdw_validate_number <- function(x, name, min_val = NULL, max_val = NULL, strictly_positive = FALSE) {
  if (!is.numeric(x) || is.logical(x) || length(x) != 1L || !is.finite(x)) {
    stop(sprintf("%s must be a single finite numeric value.", name))
  }
  if (strictly_positive && x <= 0) stop(sprintf("%s must be > 0.", name))
  if (!is.null(min_val) && x < min_val) stop(sprintf("%s must be >= %s.", name, format(min_val)))
  if (!is.null(max_val) && x > max_val) stop(sprintf("%s must be <= %s.", name, format(max_val)))
  as.numeric(x)
}

.hdw_validate_bool <- function(x, name) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop(sprintf("%s must be a single non-NA logical value.", name))
  }
  x
}

.hdw_radix_order <- function(x) {
  order(as.character(x), method = "radix")
}

.hdw_pkg_version <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) return(NA_character_)
  as.character(utils::packageVersion(pkg))
}

run_hdwgcna_metacell_network <- function(
  seurat_obj,
  group_by,
  network_group_by,
  network_group_name,
  tom_outdir,
  wgcna_name = "hdwgcna",
  tom_name = NULL,
  assay = "RNA",
  reduction = "pca",
  dims = NULL,
  gene_select = c("fraction", "variable", "all"),
  fraction = 0.05,
  k = 25L,
  max_shared = 10L,
  min_cells = 30L,
  target_metacells = 1000L,
  metacell_mode = c("average", "sum"),
  powers = c(seq(1, 10, by = 1), seq(12, 30, by = 2)),
  soft_power,
  network_type = "signed",
  cor_fnc = "bicor",
  cor_type = "pearson",
  min_module_size = 30L,
  deep_split = 4L,
  merge_cut_height = 0.2,
  detect_cut_height = 0.995,
  pam_stage = FALSE,
  reassign_modules = TRUE,
  n_hubs = 10L,
  seed = 12345L
) {
  required_pkgs <- c("hdWGCNA", "WGCNA", "Seurat", "SeuratObject", "Matrix")
  missing_pkgs <- required_pkgs[!vapply(required_pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing_pkgs) > 0L) {
    stop(sprintf("Required package(s) unavailable: %s", paste(missing_pkgs, collapse = ", ")))
  }
  suppressPackageStartupMessages({
    library(Seurat)
    # Use hdWGCNA:: calls to avoid attaching enrichR and probing its web service.
    library(WGCNA)
  })

  gene_select <- match.arg(gene_select)
  metacell_mode <- match.arg(metacell_mode)
  if (!identical(network_type, "signed")) stop("network_type must be exactly signed for this signed TOM branch.")

  if (!methods::is(seurat_obj, "Seurat")) stop("seurat_obj must be a Seurat object.")
  if (!is.character(group_by) || length(group_by) == 0L || any(is.na(group_by)) ||
      any(!nzchar(trimws(group_by))) || any(group_by != trimws(group_by)) || anyDuplicated(group_by) > 0L) {
    stop("group_by must be a non-empty character vector of unique, whitespace-trimmed metadata column names.")
  }
  network_group_by <- .hdw_validate_scalar_string(network_group_by, "network_group_by")
  network_group_name <- .hdw_validate_scalar_string(network_group_name, "network_group_name")
  wgcna_name <- .hdw_validate_scalar_string(wgcna_name, "wgcna_name")
  if (grepl("[/\\\\]", wgcna_name)) stop("wgcna_name must not contain path separators.")
  if (is.null(tom_name)) tom_name <- paste0(gsub("[^A-Za-z0-9_-]+", "_", wgcna_name), "_network")
  tom_name <- .hdw_validate_scalar_string(tom_name, "tom_name")
  if (grepl("[/\\\\]", tom_name)) stop("tom_name must not contain path separators.")
  tom_outdir <- .hdw_validate_scalar_string(tom_outdir, "tom_outdir")
  assay <- .hdw_validate_scalar_string(assay, "assay")
  reduction <- .hdw_validate_scalar_string(reduction, "reduction")

  fraction <- .hdw_validate_number(fraction, "fraction", min_val = 0, max_val = 1)
  k <- .hdw_validate_int(k, "k", min_val = 2L)
  max_shared <- .hdw_validate_int(max_shared, "max_shared", min_val = 0L)
  min_cells <- .hdw_validate_int(min_cells, "min_cells", min_val = 2L)
  target_metacells <- .hdw_validate_int(target_metacells, "target_metacells", min_val = 2L)
  soft_power <- .hdw_validate_number(soft_power, "soft_power", strictly_positive = TRUE)
  if (soft_power != floor(soft_power)) stop("soft_power must be integer-valued for blockwiseConsensusModules.")
  soft_power <- as.integer(soft_power)
  min_module_size <- .hdw_validate_int(min_module_size, "min_module_size", min_val = 3L)
  deep_split <- .hdw_validate_int(deep_split, "deep_split", min_val = 0L, max_val = 4L)
  merge_cut_height <- .hdw_validate_number(merge_cut_height, "merge_cut_height", min_val = 0, max_val = 1)
  detect_cut_height <- .hdw_validate_number(detect_cut_height, "detect_cut_height", min_val = 0, max_val = 1)
  pam_stage <- .hdw_validate_bool(pam_stage, "pam_stage")
  reassign_modules <- .hdw_validate_bool(reassign_modules, "reassign_modules")
  n_hubs <- .hdw_validate_int(n_hubs, "n_hubs", min_val = 1L)
  seed <- .hdw_validate_int(seed, "seed")

  if (!is.numeric(powers) || is.logical(powers) || length(powers) < 2L || any(!is.finite(powers)) ||
      any(powers != floor(powers)) || any(powers < 1) || anyDuplicated(powers) > 0L) {
    stop("powers must contain at least two unique positive integer values.")
  }
  powers <- as.integer(sort(unique(powers)))
  if (!(soft_power %in% powers)) {
    stop("soft_power must be one of the scanned powers so the chosen value is backed by the soft-threshold table.")
  }
  if (!(network_group_by %in% group_by)) {
    stop("network_group_by must be included in group_by so metacells never mix the network group.")
  }

  meta <- seurat_obj@meta.data
  if (is.null(meta) || nrow(meta) == 0L) stop("seurat_obj@meta.data must be non-empty.")
  if (anyDuplicated(colnames(seurat_obj)) > 0L) stop("seurat_obj cell names must be unique.")
  missing_meta <- setdiff(group_by, colnames(meta))
  if (length(missing_meta) > 0L) {
    stop(sprintf("seurat_obj metadata missing group_by column(s): %s", paste(missing_meta, collapse = ", ")))
  }
  for (nm in group_by) {
    vals <- meta[[nm]]
    if (any(is.na(vals)) || any(!nzchar(trimws(as.character(vals))))) {
      stop(sprintf("group_by metadata column %s contains NA or empty values.", nm))
    }
  }
  group_values <- as.character(meta[[network_group_by]])
  if (!(network_group_name %in% group_values)) {
    stop(sprintf("network_group_name %s is absent from metadata column %s.", network_group_name, network_group_by))
  }
  n_network_cells <- sum(group_values == network_group_name)
  if (n_network_cells < min_cells) {
    stop(sprintf(
      "network group %s has %d cells (< min_cells=%d); refusing metacell network on an underrepresented group.",
      network_group_name, n_network_cells, min_cells
    ))
  }
  if (!(assay %in% names(seurat_obj@assays))) {
    stop(sprintf("assay %s is not present in seurat_obj.", assay))
  }
  if (!(reduction %in% names(seurat_obj@reductions))) {
    stop(sprintf("reduction %s is not present in seurat_obj; compute PCA/Harmony before hdWGCNA.", reduction))
  }
  if (!is.null(dims)) {
    if (!is.numeric(dims) || length(dims) == 0L || any(!is.finite(dims)) || any(dims != floor(dims)) || any(dims < 1)) {
      stop("dims must be NULL or a vector of positive integer reduction dimensions.")
    }
    dims <- as.integer(dims)
  }

  # hdWGCNA/WGCNA write a TOM .rda as an algorithmic side effect. The caller
  # must explicitly provide tom_outdir; the path is deliberately not copied into
  # params_used so receipts remain machine-portable.
  if (!dir.exists(tom_outdir)) {
    dir.create(tom_outdir, recursive = TRUE, showWarnings = FALSE)
  }
  if (!dir.exists(tom_outdir)) stop("tom_outdir could not be created or is not a directory.")
  expected_tom <- file.path(tom_outdir, paste0(tom_name, "_TOM.rda"))

  RNGkind("Mersenne-Twister", "Inversion", "Rejection")
  set.seed(seed)

  setup_args <- list(
    seurat_obj = seurat_obj,
    gene_select = gene_select,
    fraction = fraction,
    wgcna_name = wgcna_name
  )
  if (identical(gene_select, "fraction")) setup_args$group.by <- network_group_by
  seurat_obj <- do.call(hdWGCNA::SetupForWGCNA, setup_args)
  wgcna_genes <- hdWGCNA::GetWGCNAGenes(seurat_obj, wgcna_name = wgcna_name)
  if (length(wgcna_genes) < min_module_size * 2L) {
    stop(sprintf(
      "Only %d network genes selected; need at least twice min_module_size (%d) for a meaningful two-module ceiling.",
      length(wgcna_genes), min_module_size
    ))
  }

  seurat_obj <- hdWGCNA::MetacellsByGroups(
    seurat_obj = seurat_obj,
    group.by = group_by,
    ident.group = network_group_by,
    k = k,
    reduction = reduction,
    dims = dims,
    assay = assay,
    layer = "counts",
    mode = metacell_mode,
    min_cells = min_cells,
    max_shared = max_shared,
    target_metacells = target_metacells,
    verbose = FALSE,
    wgcna_name = wgcna_name
  )
  seurat_obj <- hdWGCNA::NormalizeMetacells(seurat_obj, wgcna_name = wgcna_name)
  seurat_obj <- hdWGCNA::SetDatExpr(
    seurat_obj,
    group_name = network_group_name,
    group.by = network_group_by,
    use_metacells = TRUE,
    assay = assay,
    layer = "data",
    wgcna_name = wgcna_name
  )
  dat_expr <- hdWGCNA::GetDatExpr(seurat_obj, wgcna_name = wgcna_name)
  if (is.null(dat_expr) || nrow(dat_expr) < 5L || ncol(dat_expr) < min_module_size * 2L) {
    stop(sprintf(
      "Network expression matrix is too small after metacell construction (%d metacells x %d genes).",
      if (is.null(dat_expr)) 0L else nrow(dat_expr), if (is.null(dat_expr)) 0L else ncol(dat_expr)
    ))
  }

  seurat_obj <- hdWGCNA::TestSoftPowers(
    seurat_obj,
    powers = powers,
    networkType = network_type,
    corFnc = cor_fnc,
    wgcna_name = wgcna_name
  )
  seurat_obj <- hdWGCNA::ConstructNetwork(
    seurat_obj,
    soft_power = soft_power,
    tom_outdir = tom_outdir,
    tom_name = tom_name,
    overwrite_tom = TRUE,
    wgcna_name = wgcna_name,
    randomSeed = seed,
    corType = cor_type,
    networkType = network_type,
    TOMType = "signed",
    TOMDenom = "min",
    deepSplit = deep_split,
    pamStage = pam_stage,
    detectCutHeight = detect_cut_height,
    minModuleSize = min_module_size,
    mergeCutHeight = merge_cut_height,
    saveConsensusTOMs = TRUE
  )

  # hdWGCNA 0.4.x stores paste0(getwd(), '/', tom_path), which corrupts absolute
  # caller-supplied TOM paths on Windows. Repair the stored file pointer to the
  # actual file before ModuleConnectivity optionally reads it.
  net <- hdWGCNA::GetNetworkData(seurat_obj, wgcna_name = wgcna_name)
  if (file.exists(expected_tom)) {
    net$TOMFiles <- normalizePath(expected_tom, winslash = "/", mustWork = TRUE)
    seurat_obj <- hdWGCNA::SetNetworkData(seurat_obj, net, wgcna_name = wgcna_name)
  }

  seurat_obj <- hdWGCNA::ModuleEigengenes(
    seurat_obj,
    group.by.vars = NULL,
    verbose = FALSE,
    assay = assay,
    wgcna_name = wgcna_name
  )
  seurat_obj <- hdWGCNA::ModuleConnectivity(
    seurat_obj,
    group.by = network_group_by,
    group_name = network_group_name,
    # The sparse branch uses corSparse independently of the scan correlation.
    harmonized = FALSE,
    assay = assay,
    layer = "data",
    sparse = TRUE,
    reassign_modules = reassign_modules,
    wgcna_name = wgcna_name
  )

  power_table <- as.data.frame(hdWGCNA::GetPowerTable(seurat_obj, wgcna_name = wgcna_name))
  power_table$selected_soft_power <- power_table$Power == soft_power
  power_table <- power_table[order(power_table$Power, method = "radix"), , drop = FALSE]

  modules <- as.data.frame(hdWGCNA::GetModules(seurat_obj, wgcna_name = wgcna_name))
  if (nrow(modules) == 0L || !all(c("gene_name", "module", "color") %in% colnames(modules))) {
    stop("hdWGCNA returned an empty or malformed module assignment table.")
  }
  modules$gene_name <- as.character(modules$gene_name)
  modules$module <- as.character(modules$module)
  modules$color <- as.character(modules$color)
  modules <- modules[.hdw_radix_order(modules$gene_name), , drop = FALSE]

  hub_df <- as.data.frame(hdWGCNA::GetHubGenes(seurat_obj, n_hubs = n_hubs, wgcna_name = wgcna_name))
  if (nrow(hub_df) > 0L) {
    hub_df$gene_name <- as.character(hub_df$gene_name)
    hub_df$module <- as.character(hub_df$module)
    hub_df <- hub_df[order(as.character(hub_df$module), -as.numeric(hub_df$kME), as.character(hub_df$gene_name), method = "radix"), , drop = FALSE]
  }

  dendro <- net$dendrograms[[1]]
  dendro_labels <- character(0)
  if (methods::is(dendro, "hclust")) {
    if (!is.null(dendro$labels) && length(dendro$labels) == length(dendro$order)) {
      dendro_labels <- as.character(dendro$labels[dendro$order])
    } else {
      # WGCNA blockwise hclust objects often omit labels; in that case the
      # integer leaf indices refer to the input gene order stored in net$colors.
      color_genes <- names(net$colors)
      dendro_labels <- as.character(color_genes[dendro$order])
      dendro_labels <- dendro_labels[!is.na(dendro_labels)]
    }
  }
  gene_tree_order <- data.frame(
    dendrogram_order = seq_along(dendro_labels),
    gene_name = dendro_labels,
    stringsAsFactors = FALSE
  )
  if (nrow(gene_tree_order) > 0L) {
    ix <- match(gene_tree_order$gene_name, modules$gene_name)
    gene_tree_order$module <- modules$module[ix]
    gene_tree_order$color <- modules$color[ix]
  }

  module_sizes <- as.data.frame(table(module = modules$module), stringsAsFactors = FALSE)
  module_sizes <- module_sizes[.hdw_radix_order(module_sizes$module), , drop = FALSE]
  colnames(module_sizes)[colnames(module_sizes) == "Freq"] <- "n_genes"

  params_used <- list(
    estimator = "hdWGCNA_metacell_signed_coexpression_network",
    estimator_scope = "single declared network group; metacells are technical cell aggregates, not independent donor replicates",
    hdwgcna_version = .hdw_pkg_version("hdWGCNA"),
    wgcna_version = .hdw_pkg_version("WGCNA"),
    seurat_version = .hdw_pkg_version("Seurat"),
    seuratobject_version = .hdw_pkg_version("SeuratObject"),
    matrix_version = .hdw_pkg_version("Matrix"),
    r_version = R.version.string,
    seed = seed,
    n_input_cells = ncol(seurat_obj),
    n_input_genes = nrow(seurat_obj),
    n_network_cells = n_network_cells,
    n_metacells_network = nrow(dat_expr),
    n_network_genes = ncol(dat_expr),
    group_by = paste(group_by, collapse = "|"),
    network_group_by = network_group_by,
    network_group_name = network_group_name,
    assay = assay,
    reduction = reduction,
    dims = if (is.null(dims)) "all" else paste(dims, collapse = ","),
    gene_select = gene_select,
    fraction = fraction,
    k = k,
    max_shared = max_shared,
    min_cells = min_cells,
    target_metacells = target_metacells,
    metacell_mode = metacell_mode,
    powers = paste(powers, collapse = ","),
    soft_power = soft_power,
    network_type = network_type,
    cor_fnc = cor_fnc,
    cor_type = cor_type,
    soft_power_cor_fnc = cor_fnc,
    network_cor_type = cor_type,
    tom_type = "signed",
    kme_sparse = TRUE,
    kme_cor_fnc = "corSparse",
    kme_cor_type = "pearson",
    min_module_size = min_module_size,
    deep_split = deep_split,
    merge_cut_height = merge_cut_height,
    detect_cut_height = detect_cut_height,
    pam_stage = pam_stage,
    reassign_modules = reassign_modules,
    n_hubs = n_hubs,
    tom_write_required = TRUE,
    tom_path_recorded = FALSE,
    leakage_guard = "network_group_by included in group_by; metacells never mix network groups"
  )

  list(
    seurat_obj = seurat_obj,
    power_table = power_table,
    modules = modules,
    hub_genes = hub_df,
    module_sizes = module_sizes,
    gene_tree_order = gene_tree_order,
    dendrogram = dendro,
    network = hdWGCNA::GetNetworkData(seurat_obj, wgcna_name = wgcna_name),
    dat_expr_dim = dim(dat_expr),
    params_used = params_used
  )
}
