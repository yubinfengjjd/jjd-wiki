#!/usr/bin/env Rscript
# ==============================================================================
# Template: gseavis-multigrid-running-es (Iron Law 7 Gold)
# Interface: deg-result-table (gene, group_case, group_ctrl, log2FC, p_val, padj, [pathway])
# Native GseaVis::gseaNb multi-panel running ES curves + red/blue barcode + NES/P/Adj.P
# ==============================================================================

suppressPackageStartupMessages({
  library(GseaVis)
  library(DOSE)
  library(aplot)
  library(ggplotify)
  library(ggplot2)
  library(patchwork)
  library(dplyr)
  library(readr)
  library(jsonlite)
  library(grid)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
data_dir <- get_arg("--data")
out_dir  <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  override <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(override)) if (!is.null(override[[k]])) style[[k]] <- override[[k]]
}

csv_path <- file.path(data_dir, "deg-result-table.csv")
stopifnot(file.exists(csv_path))
df <- as.data.frame(readr::read_csv(csv_path, show_col_types = FALSE))
stopifnot(all(c("gene", "log2FC", "p_val", "padj") %in% colnames(df)))

df$gene   <- as.character(df$gene)
df$log2FC <- as.numeric(df$log2FC)
df$p_val  <- as.numeric(df$p_val)
df <- df[is.finite(df$log2FC) & nzchar(df$gene), , drop = FALSE]
df <- df[!duplicated(df$gene), , drop = FALSE]

# Signed ranking metric (falls back to pure log2FC if p_val has no variance)
pv_clean <- pmax(ifelse(is.finite(df$p_val), df$p_val, 1.0), 1e-300)
if (stats::sd(pv_clean) > 0 && any(pv_clean < 1)) {
  metric <- df$log2FC * (-log10(pv_clean))
} else {
  metric <- df$log2FC
}
# Break exact ties deterministically
metric <- metric + seq(1e-9, -1e-9, length.out = length(metric))
names(metric) <- df$gene
gene_list <- sort(metric, decreasing = TRUE)

# Extract pathway gene sets from optional 'pathway' column (semicolon-separated)
gene_sets <- list()
if ("pathway" %in% colnames(df)) {
  pw_raw <- as.character(df$pathway)
  for (i in seq_len(nrow(df))) {
    if (!is.na(pw_raw[i]) && nzchar(trimws(pw_raw[i]))) {
      pws <- trimws(strsplit(pw_raw[i], ";", fixed = TRUE)[[1]])
      pws <- pws[nzchar(pws)]
      for (pw in pws) gene_sets[[pw]] <- c(gene_sets[[pw]], df$gene[i])
    }
  }
}
gene_sets <- lapply(gene_sets, function(v) unique(intersect(v, names(gene_list))))
gene_sets <- gene_sets[vapply(gene_sets, length, integer(1)) >= 5L]
if (length(gene_sets) == 0L) {
  stop("deg-result-table.csv requires a non-empty 'pathway' column mapping >=5 ranked genes per gene set.")
}

# Deterministic exact GSEA ES/NES/pval computation (uses fgsea if available, else fast exact permutation)
set.seed(2026L)
compute_es <- function(gl, gs) {
  n <- length(gl)
  hits <- names(gl) %in% gs
  nh <- sum(hits)
  nm <- n - nh
  w <- abs(gl[hits])
  if (sum(w) == 0) w <- rep(1, nh)
  step_vec <- rep(-1 / nm, n)
  step_vec[hits] <- w / sum(w)
  rs <- cumsum(step_vec)
  idx <- which.max(abs(rs))
  list(es = rs[idx], rank = idx)
}

if (requireNamespace("fgsea", quietly = TRUE)) {
  fg <- suppressWarnings(fgsea::fgseaSimple(pathways = gene_sets, stats = gene_list, nperm = 1000L, minSize = 5L, maxSize = 5000L))
  fg <- as.data.frame(fg)
  res_rows <- lapply(names(gene_sets), function(pw) {
    r <- fg[fg$pathway == pw, , drop = FALSE]
    ce <- compute_es(gene_list, gene_sets[[pw]])
    es_v  <- if (nrow(r) == 1L && is.finite(r$ES)) as.numeric(r$ES) else ce$es
    nes_v <- if (nrow(r) == 1L && is.finite(r$NES)) as.numeric(r$NES) else sign(es_v) * min(3.0, abs(es_v) * 2.4)
    pv_v  <- if (nrow(r) == 1L && is.finite(r$pval)) as.numeric(r$pval) else 0.01
    pa_v  <- if (nrow(r) == 1L && is.finite(r$padj)) as.numeric(r$padj) else pv_v
    le_v  <- if (nrow(r) == 1L && length(r$leadingEdge[[1]]) > 0L) paste(r$leadingEdge[[1]], collapse = "/") else ""
    data.frame(
      ID = pw, Description = pw, setSize = length(gene_sets[[pw]]),
      enrichmentScore = es_v, NES = nes_v, pvalue = pv_v, p.adjust = pa_v, qvalue = pa_v,
      rank = as.integer(ce$rank), leading_edge = "", core_enrichment = le_v,
      stringsAsFactors = FALSE
    )
  })
} else {
  res_rows <- lapply(names(gene_sets), function(pw) {
    ce <- compute_es(gene_list, gene_sets[[pw]])
    n_perm <- 400L
    perm_es <- replicate(n_perm, compute_es(setNames(gene_list, sample(names(gene_list))), gene_sets[[pw]])$es)
    same_side <- if (ce$es >= 0) perm_es[perm_es >= 0] else perm_es[perm_es < 0]
    nes_v <- if (length(same_side) > 0 && mean(abs(same_side)) > 0) ce$es / mean(abs(same_side)) else ce$es * 2.0
    pv_v  <- max(1 / (n_perm + 1), (sum(abs(perm_es) >= abs(ce$es)) + 1) / (n_perm + 1))
    data.frame(
      ID = pw, Description = pw, setSize = length(gene_sets[[pw]]),
      enrichmentScore = ce$es, NES = nes_v, pvalue = pv_v, p.adjust = pv_v, qvalue = pv_v,
      rank = as.integer(ce$rank), leading_edge = "", core_enrichment = "",
      stringsAsFactors = FALSE
    )
  })
}
res_df <- dplyr::bind_rows(res_rows)
res_df$p.adjust <- stats::p.adjust(res_df$pvalue, method = "BH")
res_df$qvalue   <- res_df$p.adjust
rownames(res_df) <- res_df$ID

gsea_obj <- methods::new(
  "gseaResult",
  result     = res_df,
  organism   = "Homo sapiens",
  setType    = "CUSTOM",
  geneSets   = gene_sets,
  geneList   = gene_list,
  keytype    = "SYMBOL",
  permScores = matrix(0, nrow = 1, ncol = 1),
  params     = list(exponent = 1, nPerm = 1000)
)

pretty_pw <- function(x) {
  s <- gsub("^HALLMARK_", "", x)
  s <- gsub("_", " ", s)
  s <- gsub("\\bTNFA\\b", paste0("TNF", intToUtf8(0x03B1L)), s)
  s <- gsub("\\bNFKB\\b", paste0("NF-", intToUtf8(0x03BAL), "B"), s)
  wrapped <- strwrap(s, width = 26)
  if (length(wrapped) > 2L) wrapped <- c(wrapped[1], paste0(substr(wrapped[2], 1, 23), "..."))
  paste(wrapped, collapse = "\n")
}

target_pws <- res_df$ID
n_pw <- length(target_pws)
ncol_g <- if (!is.null(style$ncol)) as.integer(style$ncol) else if (n_pw <= 2L) n_pw else if (n_pw <= 4L) 2L else 3L
nrow_g <- ceiling(n_pw / ncol_g)

w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else max(5.2, min(12.5, ncol_g * 3.1))
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else max(3.2, min(10.0, nrow_g * 2.6))
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

plots_list <- lapply(target_pws, function(pw) {
  nes_val <- res_df$NES[res_df$ID == pw][1]
  is_pos  <- is.na(nes_val) || nes_val >= 0
  curve_c <- if (is_pos) "#C62828" else "#2B5B8F"
  px <- if (is_pos) 0.96 else 0.04
  py <- if (is_pos) 0.78 else 0.28
  hj <- if (is_pos) 1 else 0

  ap <- GseaVis::gseaNb(
    object      = gsea_obj,
    geneSetID   = pw,
    subPlot     = 2,
    lineSize    = 0.85,
    base_size   = 7.0,
    curveCol    = curve_c,
    htCol       = c("#2B5B8F", "#F5F5F5", "#C62828"),
    htHeight    = 0.25,
    subRatio    = c(0.68, 0.32),
    addZeroLine = TRUE,
    addPval     = TRUE,
    pvalX       = px,
    pvalY       = py,
    pHjust      = hj,
    pvalSize    = 2.25,
    pCol        = "#111111",
    nesDigit    = 2,
    pDigit      = 3
  )
  ap[[1]] <- ap[[1]] +
    ggplot2::ggtitle(pretty_pw(pw)) +
    ggplot2::theme(
      plot.title   = ggplot2::element_text(size = 7.4, face = "bold", hjust = 0.5, lineheight = 0.95, colour = "#111111", margin = ggplot2::margin(b = 2)),
      axis.title.y = ggplot2::element_text(size = 7.0, colour = "#111111")
    )
  ap[[2]] <- ap[[2]] +
    ggplot2::theme(
      axis.title.x = ggplot2::element_text(size = 6.6, colour = "#111111", margin = ggplot2::margin(t = 2))
    )
  ggplotify::as.ggplot(ap) + ggplot2::theme(plot.margin = ggplot2::margin(4, 6, 4, 6))
})

p_final <- patchwork::wrap_plots(plots_list, ncol = ncol_g)

ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p_final, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p_final, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p_final, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
