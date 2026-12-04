# CellChat-style ligand-receptor communication aggregation, pathway ranking, and sender-receiver matrix.
# Adapted from Cai et al., npj Precision Oncology 2026 (05_crosstalk_metabolism.R).
# Three-layer governance compliant: pre-coercion finite numeric validation on prob/pval,
# explicit NA/non-finite handling with honest drop counts, locale-invariant C-radix byte-order sorting,
# and complete params_used receipt.

.sort_c <- function(x) {
  x <- as.character(x)
  if (length(x) <= 1L) return(x)
  x[order(x, method = "radix")]
}

run_cellchat_lr_inference <- function(
  lr_df,
  pval_cutoff = 0.05,
  min_prob = 0,
  drop_na = TRUE
) {
  if (!is.data.frame(lr_df) || nrow(lr_df) == 0L) {
    stop("lr_df must be a non-empty data.frame")
  }
  if (!is.numeric(pval_cutoff) || length(pval_cutoff) != 1L || !is.finite(pval_cutoff) || pval_cutoff <= 0 || pval_cutoff > 1) {
    stop("pval_cutoff must be a finite numeric value in (0, 1]")
  }
  if (!is.numeric(min_prob) || length(min_prob) != 1L || !is.finite(min_prob) || min_prob < 0) {
    stop("min_prob must be a finite non-negative numeric value")
  }
  if (!is.logical(drop_na) || length(drop_na) != 1L || is.na(drop_na)) {
    stop("drop_na must be TRUE or FALSE")
  }

  req <- c("source", "target", "ligand", "receptor", "pathway_name", "prob", "pval")
  missing <- setdiff(req, colnames(lr_df))
  if (length(missing) > 0L) {
    stop("Missing required LR columns: ", paste(missing, collapse = ", "))
  }

  # Strict pre-coercion numeric validation on prob & pval (reject unparseable strings & Inf)
  parse_strict_num <- function(x, col_name) {
    if (is.numeric(x)) {
      v <- as.numeric(x)
    } else if (is.character(x) || is.factor(x)) {
      xc <- trimws(as.character(x))
      is_miss <- is.na(xc) | !nzchar(xc)
      v <- suppressWarnings(as.numeric(xc))
      bad <- !is_miss & is.na(v)
      if (any(bad)) {
        stop(sprintf("Column '%s' contains non-numeric value(s) (first: '%s')", col_name, xc[which(bad)[1L]]))
      }
      v[is_miss] <- NA_real_
    } else {
      stop(sprintf("Column '%s' must be numeric", col_name))
    }
    if (any(is.infinite(v))) {
      stop(sprintf("Column '%s' contains infinite (+/-Inf) values", col_name))
    }
    v
  }

  prob_num <- parse_strict_num(lr_df$prob, "prob")
  pval_num <- parse_strict_num(lr_df$pval, "pval")
  if (any(prob_num < 0, na.rm = TRUE)) {
    stop("Column 'prob' contains negative values")
  }
  if (any(pval_num < 0 | pval_num > 1, na.rm = TRUE)) {
    stop("Column 'pval' contains values outside [0, 1]")
  }

  n_input_rows <- nrow(lr_df)
  na_mask <- is.na(prob_num) | is.na(pval_num)
  n_na_dropped <- sum(na_mask)
  if (n_na_dropped > 0L && !isTRUE(drop_na)) {
    stop(sprintf("Found %d row(s) with NA in prob/pval and drop_na=FALSE", n_na_dropped))
  }

  df <- lr_df[!na_mask, , drop = FALSE]
  df$prob <- prob_num[!na_mask]
  df$pval <- pval_num[!na_mask]

  for (cc in c("source", "target", "ligand", "receptor", "pathway_name")) {
    cv <- as.character(df[[cc]])
    if (anyNA(cv) || any(!nzchar(trimws(cv)))) {
      stop(sprintf("Column '%s' contains NA or blank values", cc))
    }
    df[[cc]] <- cv
  }

  sig <- df[df$pval < pval_cutoff & df$prob > min_prob, , drop = FALSE]
  if (nrow(sig) == 0L) {
    stop("No significant L-R interactions remained after filtering")
  }
  rownames(sig) <- NULL

  # 1. Pathway-level communication probability aggregation & locale-invariant C-radix ranking
  pw_split <- split(sig, sig$pathway_name)
  pathway_ranking <- do.call(rbind, lapply(.sort_c(names(pw_split)), function(pw) {
    sub <- pw_split[[pw]]
    data.frame(
      pathway_name = pw,
      total_prob = round(sum(sub$prob), 6),
      mean_prob = round(mean(sub$prob), 6),
      max_prob = round(max(sub$prob), 6),
      n_edges = nrow(sub),
      n_unique_lr = length(unique(paste(sub$ligand, sub$receptor, sep = "_"))),
      n_sources = length(unique(sub$source)),
      n_targets = length(unique(sub$target)),
      stringsAsFactors = FALSE
    )
  }))
  pathway_ranking <- pathway_ranking[
    order(-pathway_ranking$total_prob, -pathway_ranking$n_edges, pathway_ranking$pathway_name, method = "radix"),
    ,
    drop = FALSE
  ]
  pathway_ranking$rank <- seq_len(nrow(pathway_ranking))
  rownames(pathway_ranking) <- NULL

  # 2. Directed sender -> receiver interaction count and total probability matrix (locale-invariant C-radix order)
  pair_key <- paste(sig$source, sig$target, sep = "||")
  pair_split <- split(sig, pair_key)
  sender_receiver <- do.call(rbind, lapply(.sort_c(names(pair_split)), function(pk) {
    sub <- pair_split[[pk]]
    pw_tab <- table(sub$pathway_name)
    pw_names <- names(pw_tab)
    pw_ord <- pw_names[order(-as.integer(pw_tab), pw_names, method = "radix")]
    data.frame(
      source = as.character(sub$source[1]),
      target = as.character(sub$target[1]),
      n_interactions = nrow(sub),
      total_prob = round(sum(sub$prob), 6),
      mean_prob = round(mean(sub$prob), 6),
      top_pathway = pw_ord[1L],
      stringsAsFactors = FALSE
    )
  }))
  sender_receiver <- sender_receiver[
    order(-sender_receiver$n_interactions, -sender_receiver$total_prob, sender_receiver$source, sender_receiver$target, method = "radix"),
    ,
    drop = FALSE
  ]
  rownames(sender_receiver) <- NULL

  # Explicit C-radix factor levels eliminate locale-dependent xtabs row/column ordering!
  src_levels <- .sort_c(unique(sender_receiver$source))
  tgt_levels <- .sort_c(unique(sender_receiver$target))
  sr_fac <- data.frame(
    source = factor(sender_receiver$source, levels = src_levels),
    target = factor(sender_receiver$target, levels = tgt_levels),
    n_interactions = sender_receiver$n_interactions,
    stringsAsFactors = FALSE
  )
  count_tab <- stats::xtabs(n_interactions ~ source + target, data = sr_fac)
  count_tab <- count_tab[src_levels, tgt_levels, drop = FALSE]
  count_matrix <- data.frame(
    source = rownames(count_tab),
    as.data.frame.matrix(count_tab),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  rownames(count_matrix) <- NULL

  # 3. Outgoing / incoming signaling hub strength per cell type (locale-invariant C-radix tie-break)
  all_cells <- .sort_c(unique(c(as.character(sig$source), as.character(sig$target))))
  out_n <- stats::setNames(integer(length(all_cells)), all_cells)
  in_n <- stats::setNames(integer(length(all_cells)), all_cells)
  out_p <- stats::setNames(numeric(length(all_cells)), all_cells)
  in_p <- stats::setNames(numeric(length(all_cells)), all_cells)
  for (i in seq_len(nrow(sender_receiver))) {
    s <- sender_receiver$source[i]
    t <- sender_receiver$target[i]
    out_n[s] <- out_n[s] + sender_receiver$n_interactions[i]
    in_n[t] <- in_n[t] + sender_receiver$n_interactions[i]
    out_p[s] <- out_p[s] + sender_receiver$total_prob[i]
    in_p[t] <- in_p[t] + sender_receiver$total_prob[i]
  }
  hub_strength <- data.frame(
    cell_type = all_cells,
    outgoing_count = as.integer(out_n),
    incoming_count = as.integer(in_n),
    outgoing_prob = round(as.numeric(out_p), 6),
    incoming_prob = round(as.numeric(in_p), 6),
    stringsAsFactors = FALSE
  )
  hub_strength <- hub_strength[
    order(-(hub_strength$outgoing_prob + hub_strength$incoming_prob), hub_strength$cell_type, method = "radix"),
    ,
    drop = FALSE
  ]
  rownames(hub_strength) <- NULL

  params_used <- list(
    pval_cutoff = as.numeric(pval_cutoff),
    min_prob = as.numeric(min_prob),
    drop_na = isTRUE(drop_na),
    sort_order = "c_radix_locale_invariant",
    n_input_rows = as.integer(n_input_rows),
    n_na_dropped = as.integer(n_na_dropped),
    n_sig_rows = as.integer(nrow(sig)),
    n_pathways = as.integer(nrow(pathway_ranking)),
    n_sender_receiver_pairs = as.integer(nrow(sender_receiver)),
    n_cell_types = as.integer(length(all_cells)),
    stats_version = as.character(utils::packageVersion("stats")),
    estimator = "posthoc_lr_table_aggregation"
  )

  list(
    filtered_lr = sig,
    pathway_ranking = pathway_ranking,
    sender_receiver_long = sender_receiver,
    sender_receiver_matrix = count_matrix,
    hub_strength = hub_strength,
    params_used = params_used
  )
}
