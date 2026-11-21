# Native DoRothEA + VIPER single-cell transcription factor activity inference.
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 6F/H/I).

run_dorothea_viper_tf <- function(expr_mat, confidence = c("A", "B", "C"), minsize = 2L) {
  if (!requireNamespace("dorothea", quietly = TRUE)) stop("Missing required R package: dorothea")
  if (!requireNamespace("viper", quietly = TRUE)) stop("Missing required R package: viper")
  expr_mat <- as.matrix(expr_mat)
  lib <- pmax(colSums(expr_mat), 1)
  lognorm <- log1p(t(t(expr_mat) / lib * 10000))
  expr_z <- t(scale(t(lognorm)))
  expr_z[is.na(expr_z)] <- 0
  env <- new.env(parent = emptyenv())
  utils::data("dorothea_hs", package = "dorothea", envir = env)
  reg <- env$dorothea_hs
  reg <- reg[reg$confidence %in% confidence & reg$target %in% rownames(expr_z), , drop = FALSE]
  vreg <- dorothea::df2regulon(reg)
  act <- viper::viper(expr_z, vreg, method = "none", minsize = as.integer(minsize), eset.filter = FALSE, pleiotropy = FALSE, verbose = FALSE)
  data.frame(cell_id = colnames(act), t(act), check.names = FALSE, stringsAsFactors = FALSE)
}
