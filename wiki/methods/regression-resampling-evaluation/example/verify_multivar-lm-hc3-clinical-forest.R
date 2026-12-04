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
source(file.path(args$code, "multivar_lm_hc3_clinical_forest.R"))

set.seed(2026L)
n <- 60L
x <- stats::rnorm(n, mean = 0, sd = 1)
age <- stats::rnorm(n, mean = 55, sd = 10)
sex <- factor(sample(c("F", "M"), n, replace = TRUE))
ep1 <- 1.5 + 0.8 * x + 0.03 * age + stats::rnorm(n, 0, 0.6)
ep2 <- 2.0 + 0.6 * x - 0.02 * age + stats::rnorm(n, 0, 0.2 + 0.8 * abs(x))
ep3 <- 1.0 + 0.15 * x + 0.01 * age + stats::rnorm(n, 0, 0.9)

df <- data.frame(
  patient_id = paste0("PT_", sprintf("%03d", seq_len(n))),
  cnbp_score = x,
  age = age,
  sex = sex,
  DAS28_CRP = ep1,
  ESR_score = ep2,
  CRP_score = ep3,
  stringsAsFactors = FALSE
)

# 1) HC3 mode (production default), OLS mode, and non-default HC0 mode
res_hc3 <- run_multivar_lm_hc3_clinical_forest(
  df = df, predictor_col = "cnbp_score", endpoints = c("DAS28_CRP", "ESR_score"),
  cov_cols = c("age", "sex"), sample_col = "patient_id",
  hc_type = "HC3", forest_inference = "HC3", p_adjust_method = "BH", conf_level = 0.95
)

res_ols <- run_multivar_lm_hc3_clinical_forest(
  df = df, predictor_col = "cnbp_score", endpoints = c("DAS28_CRP", "ESR_score"),
  cov_cols = c("age", "sex"), sample_col = "patient_id",
  hc_type = "HC3", forest_inference = "OLS", p_adjust_method = "BH", conf_level = 0.95
)

res_hc0 <- run_multivar_lm_hc3_clinical_forest(
  df = df, predictor_col = "cnbp_score", endpoints = c("DAS28_CRP", "ESR_score"),
  cov_cols = c("age", "sex"), sample_col = "patient_id",
  hc_type = "HC0", forest_inference = "HC0", p_adjust_method = "BH", conf_level = 0.95
)

# 2) Stage 8 corner-case guard: mismatched hc_type="HC0" vs forest_inference="HC3" MUST error!
hc_mismatch_caught <- FALSE
tryCatch(
  run_multivar_lm_hc3_clinical_forest(
    df = df, predictor_col = "cnbp_score", endpoints = c("DAS28_CRP"),
    cov_cols = c("age", "sex"), sample_col = "patient_id",
    hc_type = "HC0", forest_inference = "HC3"
  ),
  error = function(e) { hc_mismatch_caught <<- grepl("Inconsistent hc_type", conditionMessage(e)) }
)

# 3) Verify duplicate sample_id rejection guard
df_dup <- rbind(df, df[1, ])
dup_caught <- FALSE
tryCatch(
  run_multivar_lm_hc3_clinical_forest(df_dup, "cnbp_score", c("DAS28_CRP"), sample_col = "patient_id"),
  error = function(e) { dup_caught <<- grepl("Duplicate sample IDs", conditionMessage(e)) }
)

# 4) Verify missing declared covariate column rejection guard
df_nosex <- df[, setdiff(colnames(df), "sex"), drop = FALSE]
missing_cov_caught <- FALSE
tryCatch(
  run_multivar_lm_hc3_clinical_forest(
    df_nosex, "cnbp_score", c("DAS28_CRP"), cov_cols = c("age", "sex"), sample_col = "patient_id"
  ),
  error = function(e) {
    msg <- conditionMessage(e)
    missing_cov_caught <<- grepl("Missing declared covariate", msg) && grepl("sex", msg)
  }
)

# 4b) 3-endpoint Bonferroni non-BH guard:
# MUST NOT emit fdr_bh_* columns or masquerade Bonferroni as BH fdr; requesting BH forest_table with bonferroni MUST error
res_bonf <- run_multivar_lm_hc3_clinical_forest(
  df = df, predictor_col = "cnbp_score", endpoints = c("DAS28_CRP", "ESR_score", "CRP_score"),
  cov_cols = c("age", "sex"), sample_col = "patient_id",
  hc_type = "HC3", forest_inference = "HC3", p_adjust_method = "bonferroni", conf_level = 0.95
)
bonf_res <- res_bonf$results
expected_bonf_hc <- stats::p.adjust(bonf_res$p_value_hc, method = "bonferroni")
expected_bh_hc   <- stats::p.adjust(bonf_res$p_value_hc, method = "BH")
bonf_ft_rejected <- FALSE
tryCatch(
  run_multivar_lm_hc3_clinical_forest(
    df = df, predictor_col = "cnbp_score", endpoints = c("DAS28_CRP", "ESR_score", "CRP_score"),
    cov_cols = c("age", "sex"), sample_col = "patient_id",
    hc_type = "HC3", forest_inference = "HC3", p_adjust_method = "bonferroni",
    return_forest_table = TRUE
  ),
  error = function(e) { bonf_ft_rejected <<- grepl("p_adjust_method='bonferroni'", conditionMessage(e), fixed = TRUE) }
)
stopifnot(
  nrow(bonf_res) == 3L,
  identical(unique(bonf_res$p_adjust_method), "bonferroni"),
  all(c("p_adj_ols", "p_adj_hc", "p_adj_hc3") %in% colnames(bonf_res)),
  !any(grepl("^fdr_bh", colnames(bonf_res))),
  isTRUE(all.equal(bonf_res$p_adj_hc, expected_bonf_hc, tolerance = 1e-12)),
  isTRUE(all.equal(bonf_res$p_adj_hc3, expected_bonf_hc, tolerance = 1e-12)),
  max(abs(expected_bonf_hc - expected_bh_hc)) > 1e-3,
  is.null(res_bonf$forest_table),
  isFALSE(res_bonf$params_used$bh_fdr_columns_emitted),
  isFALSE(res_bonf$params_used$forest_table_generated),
  isTRUE(bonf_ft_rejected)
)

full_res <- res_hc3$results
ft_hc3 <- res_hc3$forest_table
ft_ols <- res_ols$forest_table
ft_hc0 <- res_hc0$forest_table
req_forest_cols <- c("label", "beta", "lower", "upper", "p_value", "fdr", "n", "null_value")

stopifnot(
  nrow(full_res) == 2L,
  all(is.finite(full_res$beta)),
  all(is.finite(full_res$se_ols)),
  all(is.finite(full_res$se_hc3)),
  all(abs(full_res$se_hc3 - full_res$se_ols) > 1e-6),
  all(c("fdr_bh_ols", "fdr_bh_hc3", "se_hc", "fdr_bh_hc", "shapiro_resid_p", "heteroscedasticity_p", "max_cooks_d") %in% colnames(full_res)),
  # HC0 assertions: honest se_hc0/fdr_bh_hc0 columns, NO bogus se_hc3 column, distinct SE from HC3
  all(c("se_hc0", "conf_low_hc0", "conf_high_hc0", "p_value_hc0", "fdr_bh_hc0") %in% colnames(res_hc0$results)),
  !("se_hc3" %in% colnames(res_hc0$results)),
  all(abs(res_hc0$results$se_hc0 - full_res$se_hc3) > 1e-6),
  isTRUE(all.equal(ft_hc0$lower, res_hc0$results$conf_low_hc0, tolerance = 1e-12)),
  identical(res_hc0$params_used$hc_type, "HC0"),
  identical(res_hc0$params_used$forest_inference, "HC0"),
  identical(colnames(ft_hc3), req_forest_cols),
  identical(colnames(ft_ols), req_forest_cols),
  identical(colnames(ft_hc0), req_forest_cols),
  all(ft_hc3$lower <= ft_hc3$beta & ft_hc3$beta <= ft_hc3$upper),
  all(ft_ols$lower <= ft_ols$beta & ft_ols$beta <= ft_ols$upper),
  all(ft_hc3$null_value == 0.0),
  all(ft_ols$null_value == 0.0),
  isTRUE(all.equal(ft_hc3$lower, full_res$conf_low_hc3, tolerance = 1e-12)),
  isTRUE(all.equal(ft_hc3$upper, full_res$conf_high_hc3, tolerance = 1e-12)),
  isTRUE(all.equal(ft_hc3$p_value, full_res$p_value_hc3, tolerance = 1e-12)),
  isTRUE(all.equal(ft_hc3$fdr, full_res$fdr_bh_hc3, tolerance = 1e-12)),
  isTRUE(all.equal(ft_ols$lower, full_res$conf_low_ols, tolerance = 1e-12)),
  isTRUE(all.equal(ft_ols$upper, full_res$conf_high_ols, tolerance = 1e-12)),
  isTRUE(all.equal(ft_ols$p_value, full_res$p_value_ols, tolerance = 1e-12)),
  isTRUE(all.equal(ft_ols$fdr, full_res$fdr_bh_ols, tolerance = 1e-12)),
  all(abs(ft_hc3$lower - ft_ols$lower) > 1e-6),
  identical(res_hc3$params_used$forest_inference, "HC3"),
  identical(res_ols$params_used$forest_inference, "OLS"),
  isFALSE(res_hc3$params_used$epv_applied),
  isTRUE(hc_mismatch_caught),
  isTRUE(dup_caught),
  isTRUE(missing_cov_caught)
)

# 5) End-to-end verification: feed BOTH ft_hc3 AND ft_hc0 directly into templates/multivar-lm-adjusted-forest/code/render.R
find_render_script <- function() {
  cands <- character(0)
  code_norm <- normalizePath(args$code, mustWork = FALSE)
  cands <- c(cands, file.path(dirname(dirname(dirname(code_norm))), "templates", "multivar-lm-adjusted-forest", "code", "render.R"))
  script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(script_arg) > 0L) {
    sp <- normalizePath(sub("^--file=", "", script_arg[1]), mustWork = FALSE)
    cands <- c(cands, file.path(dirname(dirname(dirname(dirname(sp)))), "templates", "multivar-lm-adjusted-forest", "code", "render.R"))
  }
  env_root <- Sys.getenv("RWIKI_WIKI_ROOT", "")
  if (nzchar(env_root)) {
    cands <- c(cands, file.path(env_root, "templates", "multivar-lm-adjusted-forest", "code", "render.R"))
  }
  cands <- c(
    cands,
    file.path(getwd(), "wiki", "templates", "multivar-lm-adjusted-forest", "code", "render.R"),
    file.path(getwd(), "templates", "multivar-lm-adjusted-forest", "code", "render.R")
  )
  for (p in unique(cands)) {
    if (file.exists(p)) return(normalizePath(p, mustWork = TRUE))
  }
  stop("Cannot locate templates/multivar-lm-adjusted-forest/code/render.R from relative wiki paths")
}

render_script <- find_render_script()
rscript_bin <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")

run_e2e_render <- function(ft_df, tag) {
  tmp_e2e <- tempfile(paste0("e2e_forest_", tag, "_"))
  tmp_data <- file.path(tmp_e2e, "data")
  tmp_out  <- file.path(tmp_e2e, "out")
  dir.create(tmp_data, recursive = TRUE, showWarnings = FALSE)
  dir.create(tmp_out, recursive = TRUE, showWarnings = FALSE)
  on.exit(unlink(tmp_e2e, recursive = TRUE, force = TRUE), add = TRUE)
  csv_in <- file.path(tmp_data, "linear-regression-forest-table.csv")
  utils::write.csv(ft_df, csv_in, row.names = FALSE)
  back <- utils::read.csv(csv_in, stringsAsFactors = FALSE)
  stopifnot(
    isTRUE(all.equal(back$lower, ft_df$lower, tolerance = 1e-10)),
    isTRUE(all.equal(back$upper, ft_df$upper, tolerance = 1e-10)),
    isTRUE(all.equal(back$p_value, ft_df$p_value, tolerance = 1e-10)),
    isTRUE(all.equal(back$fdr, ft_df$fdr, tolerance = 1e-10))
  )
  rc <- system2(rscript_bin, args = c(render_script, "--data", tmp_data, "--out", tmp_out), stdout = TRUE, stderr = TRUE)
  rc_status <- attr(rc, "status")
  if (is.null(rc_status)) rc_status <- 0L
  pdf_path <- file.path(tmp_out, "figure.pdf")
  png_path <- file.path(tmp_out, "figure.png")
  svg_path <- file.path(tmp_out, "figure.svg")
  pdf_bytes <- if (file.exists(pdf_path)) as.integer(file.info(pdf_path)$size) else 0L
  png_bytes <- if (file.exists(png_path)) as.integer(file.info(png_path)$size) else 0L
  svg_bytes <- if (file.exists(svg_path)) as.integer(file.info(svg_path)$size) else 0L
  stopifnot(
    identical(as.integer(rc_status), 0L),
    file.exists(pdf_path), pdf_bytes > 0L,
    file.exists(png_path), png_bytes > 0L,
    file.exists(svg_path), svg_bytes > 0L
  )
  list(pdf_bytes = pdf_bytes, png_bytes = png_bytes, svg_bytes = svg_bytes)
}

e2e_hc3 <- run_e2e_render(ft_hc3, "hc3")
e2e_hc0 <- run_e2e_render(ft_hc0, "hc0")

utils::write.csv(full_res, file.path(args$out, "full_dual_inference_results.csv"), row.names = FALSE)
utils::write.csv(ft_hc3, file.path(args$out, "linear-regression-forest-table.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(res_hc3$params_used, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

writeLines(sprintf(
  '{"scope":"Synthetic 60-patient covariate-adjusted clinical regression fixture (homoscedastic + heteroscedastic + 3-endpoint Bonferroni guard); verified dual OLS+HC3/HC0 diagnostics, hc_type vs forest_inference consistency guard, non-BH Bonferroni honest p_adj_* without fdr_bh_* or mislabeled forest_table, duplicate-sample & missing-covariate guards, and end-to-end rendering for BOTH ft_hc3 and ft_hc0 via templates/multivar-lm-adjusted-forest/code/render.R.","checks":["n_endpoints=%d, epv_applied=false","hc_type_forest_inference_mismatch_rejected=true","hc0_honest_columns_and_distinct_se_verified=true","bonferroni_no_fdr_bh_mislabel_and_bh_template_rejected=true","duplicate_sample_guard_caught=true, missing_declared_covariate_rejected=true","e2e_hc3_render_exit=0 (pdf=%d, png=%d), e2e_hc0_render_exit=0 (pdf=%d, png=%d)","sandwich=%s, lmtest=%s"]}',
  nrow(full_res), e2e_hc3$pdf_bytes, e2e_hc3$png_bytes, e2e_hc0$pdf_bytes, e2e_hc0$png_bytes, res_hc3$params_used$sandwich_version, res_hc3$params_used$lmtest_version
), file.path(args$out, "checks.json"), useBytes = TRUE)
