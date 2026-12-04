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
args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "binomial_glm_epv_separation_screen.R"))

set.seed(2026L)
y <- c(rep(0L, 15L), rep(1L, 15L))
# 4 edge-case features:
# 1) GENE_VALID: overlapping distributions with genuine positive risk effect
x_valid <- c(stats::rnorm(15L, mean = 0.0, sd = 1.0), stats::rnorm(15L, mean = 1.6, sd = 1.0))
# 2) GENE_CONST: zero variance
x_const <- rep(2.5, 30L)
# 3) GENE_COMP_SEP: strict complete separation (max(x0) < min(x1))
x_comp <- c(seq(0.1, 1.5, length.out = 15L), seq(2.0, 3.4, length.out = 15L))
# 4) GENE_QUASI_SEP: quasi-complete separation (boundary tie max(x0) == min(x1) == 1.5)
x_quasi <- c(c(seq(0.1, 1.4, length.out = 14L), 1.5), c(1.5, seq(1.6, 2.9, length.out = 14L)))

expr_mat <- rbind(
  GENE_VALID = x_valid,
  GENE_CONST = x_const,
  GENE_COMP_SEP = x_comp,
  GENE_QUASI_SEP = x_quasi
)
colnames(expr_mat) <- paste0("S", sprintf("%02d", seq_len(30L)))

res <- run_binomial_glm_epv_separation_screen(
  expr_mat = expr_mat,
  outcome01 = y,
  min_samples = 6L,
  epv_threshold = 10,
  beta_cap = 15,
  se_cap = 10,
  p_adjust_method = "BH"
)

df <- res$results
rownames(df) <- df$gene

# Regression: fractional 0.2 / 1.8 and non-binary outcomes must be rejected BEFORE any integer truncation
y_frac <- as.numeric(y)
y_frac[1] <- 0.2
y_frac[16] <- 1.8
frac_caught <- FALSE
tryCatch(
  run_binomial_glm_epv_separation_screen(expr_mat, y_frac),
  error = function(e) { frac_caught <<- grepl("strictly exact binary 0/1", conditionMessage(e)) }
)

y_nonbin <- y
y_nonbin[1] <- 2L
nonbin_caught <- FALSE
tryCatch(
  run_binomial_glm_epv_separation_screen(expr_mat, y_nonbin),
  error = function(e) { nonbin_caught <<- grepl("strictly exact binary 0/1", conditionMessage(e)) }
)

stopifnot(
  nrow(df) == 4L,
  all(df$df_predictors == 1L),
  all(df$epv_fitted == 15),
  identical(df["GENE_VALID", "separation_type"], "none"),
  identical(df["GENE_VALID", "disposition"], "retained_valid"),
  is.finite(df["GENE_VALID", "fdr_bh"]),
  identical(df["GENE_CONST", "separation_type"], "zero_variance"),
  identical(df["GENE_CONST", "disposition"], "excluded_zero_variance"),
  isFALSE(df["GENE_CONST", "is_risk_p05"]),
  identical(df["GENE_COMP_SEP", "separation_type"], "complete_separation"),
  identical(df["GENE_COMP_SEP", "disposition"], "flagged_complete_separation"),
  isFALSE(df["GENE_COMP_SEP", "is_risk_p05"]),
  identical(df["GENE_QUASI_SEP", "separation_type"], "quasi_complete_separation"),
  identical(df["GENE_QUASI_SEP", "disposition"], "flagged_quasi_complete_separation"),
  isFALSE(df["GENE_QUASI_SEP", "is_risk_p05"]),
  isTRUE(frac_caught),
  isTRUE(nonbin_caught)
)

utils::write.csv(df, file.path(args$out, "glm_epv_screen_results.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Synthetic 30-sample (15 ctrl / 15 case) 4-feature edge-case fixture (valid + zero_variance + complete_separation + quasi_complete_separation); verified exact model.frame EPV, 1D separation guards, and strict rejection of fractional 0.2/1.8 outcomes.","checks":["n_features=%d, n_retained_valid=%d","epv_fitted=15, df_predictors=1","edge_cases_detected=zero_variance/complete_separation/quasi_complete_separation","fractional_0.2_1.8_and_nonbinary_rejected=true","separated_and_constant_excluded_from_risk_call=true"]}',
  nrow(df), res$params_used$n_retained_valid
), file.path(args$out, "checks.json"), useBytes = TRUE)
