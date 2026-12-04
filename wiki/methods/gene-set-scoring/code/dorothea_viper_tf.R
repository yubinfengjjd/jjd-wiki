# Native DoRothEA + VIPER single-cell transcription factor activity inference.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 6F/H/I) & Wang et al., JTM 2026 (PMC13169754).
# Three-layer governance compliant: species parameterization (human/mouse), Windows-safe cell-chunked
# VIPER execution with exact global-Z parity for method='none' (rejecting silent chunk rescaling under
# method='scale'), regulon/target-TF coverage audit, and complete params_used receipt.

run_dorothea_viper_tf <- function(expr_mat, confidence = c("A", "B", "C"), minsize = 4L,
                                  viper_method = "none", eset_filter = FALSE, pleiotropy = FALSE,
                                  species = c("human", "mouse"), chunk_size = 5000L,
                                  target_tfs = NULL) {
  if (!requireNamespace("dorothea", quietly = TRUE)) stop("Missing required R package: dorothea")
  if (!requireNamespace("viper", quietly = TRUE)) stop("Missing required R package: viper")
  species <- match.arg(species)
  allowed_conf <- c("A", "B", "C", "D", "E")
  if (!is.character(confidence) || length(confidence) < 1L || any(!(confidence %in% allowed_conf))) {
    stop("confidence must be a non-empty subset of A, B, C, D, E")
  }
  if (length(minsize) != 1L || !is.numeric(minsize) || !is.finite(minsize) || minsize < 1 || minsize != floor(minsize)) {
    stop("minsize must be an integer >= 1")
  }
  if (!is.character(viper_method) || length(viper_method) != 1L || !(viper_method %in% c("scale", "none"))) {
    stop("viper_method must be exactly 'scale' or 'none'")
  }
  if (!is.logical(eset_filter) || length(eset_filter) != 1L || is.na(eset_filter)) stop("eset_filter must be TRUE or FALSE")
  if (!is.logical(pleiotropy) || length(pleiotropy) != 1L || is.na(pleiotropy)) stop("pleiotropy must be TRUE or FALSE")
  if (!is.null(chunk_size)) {
    if (length(chunk_size) != 1L || !is.numeric(chunk_size) || !is.finite(chunk_size) || chunk_size < 10 || chunk_size != floor(chunk_size)) {
      stop("chunk_size must be NULL or an integer >= 10")
    }
    chunk_size <- as.integer(chunk_size)
  }

  n_cells <- ncol(expr_mat)
  n_genes <- nrow(expr_mat)
  if (is.null(n_cells) || is.null(n_genes) || n_genes < 2L || n_cells < 2L) {
    stop("expr_mat must have at least 2 genes and 2 cells")
  }
  if (is.null(rownames(expr_mat)) || is.null(colnames(expr_mat))) {
    stop("expr_mat must have gene row names and cell column names")
  }

  # Load species-specific DoRothEA regulon database
  db_name <- if (identical(species, "human")) "dorothea_hs" else "dorothea_mm"
  env <- new.env(parent = emptyenv())
  utils::data(list = db_name, package = "dorothea", envir = env)
  reg_full <- env[[db_name]]
  reg_conf <- reg_full[reg_full$confidence %in% confidence, , drop = FALSE]
  reg <- reg_conf[reg_conf$target %in% rownames(expr_mat), , drop = FALSE]
  if (nrow(reg) < 1L) stop("no DoRothEA regulon target rows remain after confidence and feature filtering")
  vreg <- dorothea::df2regulon(reg)

  # Coverage audit for optional requested target_tfs
  target_tf_audit <- NULL
  if (!is.null(target_tfs)) {
    if (!is.character(target_tfs) || length(target_tfs) < 1L) stop("target_tfs must be a non-empty character vector")
    tfs_in_conf <- unique(reg$tf)
    tfs_in_all <- unique(reg_full$tf)
    target_tf_audit <- do.call(rbind, lapply(unique(target_tfs), function(tf) {
      in_sel <- tf %in% tfs_in_conf
      confs_avail <- sort(unique(reg_full$confidence[reg_full$tf == tf]))
      n_tgt_ov <- sum(reg$tf == tf)
      data.frame(
        tf = tf,
        present_in_selected_confidence = in_sel,
        n_overlapping_targets = as.integer(n_tgt_ov),
        meets_minsize = n_tgt_ov >= as.integer(minsize),
        all_db_confidences = if (length(confs_avail) > 0L) paste(confs_avail, collapse = ",") else "ABSENT",
        stringsAsFactors = FALSE
      )
    }))
    rownames(target_tf_audit) <- NULL
  }

  will_chunk <- !is.null(chunk_size) && chunk_size < n_cells
  if (will_chunk && identical(viper_method, "scale")) {
    stop("chunk_size < ncol(expr_mat) is incompatible with viper_method='scale' (per-chunk rescaling alters scores); use viper_method='none' for exact global-Z chunking or set chunk_size=NULL")
  }

  # Compute global log-normalized (and globally Z-scored for method='none') expression
  if (inherits(expr_mat, "sparseMatrix")) {
    expr_sp <- Matrix::drop0(methods::as(methods::as(methods::as(expr_mat, "dMatrix"), "generalMatrix"), "CsparseMatrix"))
    lib <- pmax(Matrix::colSums(expr_sp), 1)
    lognorm_sp <- expr_sp %*% Matrix::Diagonal(x = 10000 / lib)
    lognorm_sp@x <- log1p(lognorm_sp@x)
    lognorm_sp <- Matrix::drop0(lognorm_sp)
    colnames(lognorm_sp) <- colnames(expr_sp)
    rownames(lognorm_sp) <- rownames(expr_sp)
    # Compute exact chunk-invariant global gene mean/sd in O(nnz) sparse space (zero explicit-0 double count, zero full-dense OOM)
    if (identical(viper_method, "none")) {
      g_mean <- Matrix::rowMeans(lognorm_sp)
      row_idx <- lognorm_sp@i + 1L
      sq_sp <- lognorm_sp
      sq_sp@x <- (lognorm_sp@x - g_mean[row_idx])^2
      n_nz <- tabulate(row_idx, nbins = n_genes)
      ss_tot <- Matrix::rowSums(sq_sp) + (n_cells - n_nz) * (g_mean^2)
      g_sd <- sqrt(ss_tot / max(1, n_cells - 1))
      n_zero_var <- sum(!is.finite(g_sd) | g_sd == 0)
      run_chunk <- function(idx) {
        sub_m <- as.matrix(lognorm_sp[, idx, drop = FALSE])
        z_m <- (sub_m - g_mean) / g_sd
        z_m[!is.finite(z_m)] <- 0
        res_c <- viper::viper(
          z_m, vreg, method = "none", minsize = as.integer(minsize),
          eset.filter = isTRUE(eset_filter), pleiotropy = isTRUE(pleiotropy), verbose = FALSE
        )
        if (is.null(dim(res_c))) {
          res_c <- matrix(res_c, ncol = 1L, dimnames = list(names(res_c), colnames(sub_m)))
        }
        res_c
      }
    } else {
      n_zero_var <- NA_integer_
      viper_input <- as.matrix(lognorm_sp)
      run_chunk <- function(idx) {
        sub_m <- viper_input[, idx, drop = FALSE]
        res_c <- viper::viper(
          sub_m, vreg, method = "scale", minsize = as.integer(minsize),
          eset.filter = isTRUE(eset_filter), pleiotropy = isTRUE(pleiotropy), verbose = FALSE
        )
        if (is.null(dim(res_c))) {
          res_c <- matrix(res_c, ncol = 1L, dimnames = list(names(res_c), colnames(sub_m)))
        }
        res_c
      }
    }
  } else {
    expr_mat <- as.matrix(expr_mat)
    lib <- pmax(colSums(expr_mat), 1)
    lognorm <- log1p(sweep(expr_mat, 2L, 10000 / lib, FUN = "*"))
    if (identical(viper_method, "none")) {
      g_mean <- rowMeans(lognorm)
      g_sd <- sqrt(rowSums((lognorm - g_mean)^2) / max(1, n_cells - 1))
      n_zero_var <- sum(!is.finite(g_sd) | g_sd == 0)
      expr_z <- (lognorm - g_mean) / g_sd
      expr_z[!is.finite(expr_z)] <- 0
      viper_input <- expr_z
    } else {
      n_zero_var <- NA_integer_
      viper_input <- lognorm
    }
    run_chunk <- function(idx) {
      sub_m <- viper_input[, idx, drop = FALSE]
      res_c <- viper::viper(
        sub_m, vreg, method = viper_method, minsize = as.integer(minsize),
        eset.filter = isTRUE(eset_filter), pleiotropy = isTRUE(pleiotropy), verbose = FALSE
      )
      if (is.null(dim(res_c))) {
        res_c <- matrix(res_c, ncol = 1L, dimnames = list(names(res_c), colnames(sub_m)))
      }
      res_c
    }
  }

  if (will_chunk) {
    starts <- seq.int(1L, n_cells, by = chunk_size)
    ends <- pmin(starts + chunk_size - 1L, n_cells)
    # Prevent 1-column tail chunk (native viper::viper with eset.filter=TRUE drops matrix dims on 1-col input)
    if (length(starts) >= 2L && (ends[length(ends)] - starts[length(starts)] + 1L) == 1L) {
      ends[length(ends) - 1L] <- n_cells
      starts <- starts[-length(starts)]
      ends <- ends[-length(ends)]
    }
    chunk_mats <- lapply(seq_along(starts), function(k) {
      run_chunk(seq.int(starts[k], ends[k]))
    })
    act <- do.call(cbind, chunk_mats)
    n_chunks <- length(starts)
  } else {
    act <- run_chunk(seq_len(n_cells))
    n_chunks <- 1L
  }

  out <- data.frame(cell_id = colnames(act), t(act), check.names = FALSE, stringsAsFactors = FALSE)
  if (!is.null(target_tf_audit)) attr(out, "coverage_audit") <- target_tf_audit
  attr(out, "params_used") <- list(
    confidence = confidence,
    minsize = as.integer(minsize),
    viper_method = viper_method,
    eset_filter = eset_filter,
    pleiotropy = pleiotropy,
    species = species,
    regulon_db = db_name,
    chunk_size = chunk_size,
    chunking_used = will_chunk,
    n_chunks = as.integer(n_chunks),
    n_genes = n_genes,
    n_cells = n_cells,
    n_tfs_in_confidence = length(unique(reg_conf$tf)),
    n_tfs_scored = nrow(act),
    n_zero_var_genes = n_zero_var,
    dorothea_version = as.character(utils::packageVersion("dorothea")),
    viper_version = as.character(utils::packageVersion("viper")),
    estimator = sprintf("DoRothEA (%s, %s) + VIPER (method=%s)", db_name, paste(confidence, collapse = ""), viper_method)
  )
  out
}
