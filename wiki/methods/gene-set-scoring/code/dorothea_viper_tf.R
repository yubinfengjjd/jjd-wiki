# Native DoRothEA + VIPER single-cell transcription factor activity inference.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 6F/H/I).

run_dorothea_viper_tf <- function(expr_mat, confidence = c("A", "B", "C"), minsize = 4L,
                                  viper_method = "none", eset_filter = FALSE, pleiotropy = FALSE) {
  if (!requireNamespace("dorothea", quietly = TRUE)) stop("Missing required R package: dorothea")
  if (!requireNamespace("viper", quietly = TRUE)) stop("Missing required R package: viper")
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

  expr_mat <- as.matrix(expr_mat)
  lib <- pmax(colSums(expr_mat), 1)
  lognorm <- log1p(t(t(expr_mat) / lib * 10000))
  viper_input <- if (identical(viper_method, "none")) {
    expr_z <- t(scale(t(lognorm)))
    expr_z[is.na(expr_z)] <- 0
    expr_z
  } else {
    lognorm
  }
  env <- new.env(parent = emptyenv())
  utils::data("dorothea_hs", package = "dorothea", envir = env)
  reg <- env$dorothea_hs
  reg <- reg[reg$confidence %in% confidence & reg$target %in% rownames(viper_input), , drop = FALSE]
  if (nrow(reg) < 1L) stop("no DoRothEA regulon target rows remain after confidence and feature filtering")
  vreg <- dorothea::df2regulon(reg)
  act <- viper::viper(
    viper_input, vreg, method = viper_method, minsize = as.integer(minsize),
    eset.filter = isTRUE(eset_filter), pleiotropy = isTRUE(pleiotropy), verbose = FALSE
  )
  out <- data.frame(cell_id = colnames(act), t(act), check.names = FALSE, stringsAsFactors = FALSE)
  attr(out, "params_used") <- list(
    confidence = confidence,
    minsize = as.integer(minsize),
    viper_method = viper_method,
    eset_filter = eset_filter,
    pleiotropy = pleiotropy
  )
  out
}
