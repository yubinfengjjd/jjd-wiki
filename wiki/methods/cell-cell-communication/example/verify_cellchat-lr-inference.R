#!/usr/bin/env Rscript
# Verification driver for cell-cell-communication / cellchat-lr-inference

parse_args <- function(argv) {
  out <- list()
  i <- 1L
  while (i <= length(argv)) {
    if (startsWith(argv[i], "--") && i < length(argv)) {
      out[[substring(argv[i], 3L)]] <- argv[i + 1L]
      i <- i + 2L
    } else {
      i <- i + 1L
    }
  }
  out
}
expect_error <- function(expr) {
  err <- tryCatch({ force(expr); NULL }, error = function(e) e)
  stopifnot(inherits(err, "error"))
  invisible(err)
}

args <- parse_args(commandArgs(trailingOnly = TRUE))
dir.create(args$out, recursive = TRUE, showWarnings = FALSE)
source(file.path(args$code, "cellchat_lr_inference.R"))

lr_df <- utils::read.csv(file.path(args$example, "cai_cellchat_lr_slice.csv"), stringsAsFactors = FALSE)
res <- run_cellchat_lr_inference(lr_df, pval_cutoff = 0.05, min_prob = 0)
pu <- res$params_used

stopifnot(
  nrow(res$pathway_ranking) >= 5L,
  all(diff(res$pathway_ranking$total_prob) <= 1e-12),
  sum(res$sender_receiver_long$n_interactions) == nrow(res$filtered_lr),
  sum(res$hub_strength$outgoing_count) == sum(res$hub_strength$incoming_count),
  identical(pu$n_input_rows, nrow(lr_df)),
  identical(pu$n_sig_rows, nrow(res$filtered_lr)),
  identical(pu$n_pathways, nrow(res$pathway_ranking)),
  identical(pu$estimator, "posthoc_lr_table_aggregation"),
  identical(pu$sort_order, "c_radix_locale_invariant"),
  nzchar(pu$stats_version)
)

# Round 2 MAJOR regression: mixed-case/underscore cell type names MUST sort in C-radix ASCII order regardless of locale!
mix_df <- data.frame(
  source = c("a_cell", "A_cell", "C1_Fib", "C10_Fib"),
  target = c("b_cell", "B_cell", "T_cd8", "T_CD4"),
  ligand = c("L1", "L2", "L3", "L4"),
  receptor = c("R1", "R2", "R3", "R4"),
  pathway_name = c("pw_b", "PW_A", "pw_a", "PW_B"),
  prob = c(0.1, 0.1, 0.1, 0.1),
  pval = c(0.01, 0.01, 0.01, 0.01),
  stringsAsFactors = FALSE
)
res_mix <- run_cellchat_lr_inference(mix_df)
# Strict C-ASCII byte order puts uppercase ('A'..'Z') before lowercase ('a'..'z') and 'C10_Fib' before 'C1_Fib'
stopifnot(
  identical(res_mix$sender_receiver_matrix$source, c("A_cell", "C10_Fib", "C1_Fib", "a_cell")),
  identical(colnames(res_mix$sender_receiver_matrix)[-1L], c("B_cell", "T_CD4", "T_cd8", "b_cell")),
  identical(res_mix$pathway_ranking$pathway_name, c("PW_A", "PW_B", "pw_a", "pw_b"))
)

# Negative guards: non-numeric prob string, Inf prob, pval > 1, NA with drop_na=FALSE, missing col
bad_str <- lr_df; bad_str$prob <- as.character(bad_str$prob); bad_str$prob[1] <- "not_a_number"
expect_error(run_cellchat_lr_inference(bad_str))
bad_inf <- lr_df; bad_inf$prob[1] <- Inf
expect_error(run_cellchat_lr_inference(bad_inf))
bad_pv <- lr_df; bad_pv$pval[1] <- 1.5
expect_error(run_cellchat_lr_inference(bad_pv))
bad_na <- lr_df; bad_na$prob[1] <- NA_real_
expect_error(run_cellchat_lr_inference(bad_na, drop_na = FALSE))
res_na_ok <- run_cellchat_lr_inference(bad_na, drop_na = TRUE)
stopifnot(identical(res_na_ok$params_used$n_na_dropped, 1L))
expect_error(run_cellchat_lr_inference(lr_df[, setdiff(colnames(lr_df), "pathway_name"), drop = FALSE]))

utils::write.csv(res$pathway_ranking, file.path(args$out, "pathway_ranking.csv"), row.names = FALSE)
utils::write.csv(res$sender_receiver_matrix, file.path(args$out, "sender_receiver_matrix.csv"), row.names = FALSE)
utils::write.csv(res$hub_strength, file.path(args$out, "hub_strength.csv"), row.names = FALSE)
if (requireNamespace("jsonlite", quietly = TRUE)) {
  jsonlite::write_json(pu, file.path(args$out, "params_used.json"), auto_unbox = TRUE, pretty = TRUE)
}

checks_json <- sprintf(
  '{\n  "scope": "Real Cai 2026 CellChat LR slice (%d significant edges); verified pre-coercion finite numeric guards, pathway ranking, sender-receiver conservation, negative-path rejections, and complete params_used.",\n  "checks": [\n    "significant_lr_edges=%d, pathways_ranked=%d",\n    "pathway_total_prob_monotone_nonincreasing=true",\n    "sender_receiver_pair_count=%d, hub_in_out_balanced=true",\n    "pre_coercion_numeric_and_na_guards_verified=true",\n    "params_used_with_versions_complete=true"\n  ]\n}\n',
  nrow(res$filtered_lr), nrow(res$filtered_lr), nrow(res$pathway_ranking),
  nrow(res$sender_receiver_long)
)
writeLines(checks_json, con = file.path(args$out, "checks.json"), useBytes = TRUE)
