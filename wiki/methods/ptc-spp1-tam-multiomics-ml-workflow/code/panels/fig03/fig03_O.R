#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 3 Panel O (Atomic Panel Script)
# Native Package: GseaVis::gseaNb (0.1.3) — 2x2 Hallmark GSEA Plots (L2)
# Exact Step 05 Ranking Metric: logFC * -log10(pmax(pval, .Machine$double.xmin))
# Physical Size : 4.90 x 4.60 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(GseaVis)
  library(DOSE)
  library(aplot)
  library(ggplotify)
  library(patchwork)
  library(grid)
})

gh <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_spp1_gsea_hallmark.tsv"), data.table = FALSE)
gc_df <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_spp1_gsea_curves.tsv"), data.table = FALSE)
rk <- data.table::fread(file.path(DATA_DIR, "fig03", "fig03_spp1_deg_rank.tsv"), data.table = FALSE)
stopifnot(nrow(gh) >= 4, nrow(gc_df) > 1000, nrow(rk) > 1000)

pw_map <- c(
  "HALLMARK_TNFA_SIGNALING_VIA_NFKB"           = paste0("TNF", intToUtf8(0x03B1L), " Signaling Via NF-", intToUtf8(0x03BAL), "B"),
  "HALLMARK_HYPOXIA"                           = "Hypoxia",
  "HALLMARK_EPITHELIAL_MESENCHYMAL_TRANSITION" = "Epithelial Mesenchymal Transition",
  "HALLMARK_KRAS_SIGNALING_UP"                 = "KRAS Signaling UP"
)
target_pws <- names(pw_map)

# Exact Step 05 / 05c ranking metric: logFC * -log10(pmax(pval, .Machine$double.xmin))
metric <- rk$logFC * (-log10(pmax(rk$pval, .Machine$double.xmin)))
names(metric) <- rk$feature
metric <- metric[!duplicated(names(metric))]
gene_list <- sort(metric, decreasing = TRUE)

gene_sets <- lapply(target_pws, function(pw) {
  hits <- gc_df$gene[gc_df$pathway == pw & (gc_df$is_hit == TRUE | gc_df$is_hit == "TRUE")]
  unique(intersect(hits, names(gene_list)))
})
names(gene_sets) <- target_pws

res_df <- gh %>%
  dplyr::filter(pathway %in% target_pws) %>%
  dplyr::mutate(
    ID              = pathway,
    Description     = unname(pw_map[pathway]),
    setSize         = as.integer(size),
    enrichmentScore = as.numeric(ES),
    NES             = as.numeric(NES),
    pvalue          = as.numeric(pval),
    p.adjust        = as.numeric(padj),
    qvalue          = as.numeric(padj),
    rank            = 1000L,
    leading_edge    = "",
    core_enrichment = ifelse(is.na(leadingEdge), "", gsub(";", "/", leadingEdge, fixed = TRUE))
  ) %>%
  dplyr::select(ID, Description, setSize, enrichmentScore, NES, pvalue, p.adjust, qvalue, rank, leading_edge, core_enrichment)
rownames(res_df) <- res_df$ID

gsea_obj <- methods::new(
  "gseaResult",
  result     = res_df,
  organism   = "Homo sapiens",
  setType    = "HALLMARK",
  geneSets   = gene_sets,
  geneList   = gene_list,
  keytype    = "SYMBOL",
  permScores = matrix(0, nrow = 1, ncol = 1),
  params     = list(exponent = 1, nPerm = 1000)
)

# Render 4 subplots via native GseaVis::gseaNb and assert exact ES peak parity (< 1e-10)
plot_peaks   <- numeric(length(target_pws))
frozen_es    <- numeric(length(target_pws))
curve_peaks  <- numeric(length(target_pws))
names(plot_peaks) <- names(frozen_es) <- names(curve_peaks) <- target_pws

plots4 <- lapply(seq_along(target_pws), function(idx) {
  pw <- target_pws[idx]
  ap <- GseaVis::gseaNb(
    object      = gsea_obj,
    geneSetID   = pw,
    subPlot     = 2,
    lineSize    = 0.85,
    base_size   = 6.8,
    curveCol    = "#C62828",
    htCol       = c("#2B5B8F", "#F5F5F5", "#C62828"),
    htHeight    = 0.25,
    subRatio    = c(0.68, 0.32),
    addZeroLine = TRUE,
    addPval     = TRUE,
    pvalX       = 0.96,
    pvalY       = 0.78,
    pHjust      = 1,
    pvalSize    = 2.1,
    pCol        = TOKEN_INK_PRIMARY,
    nesDigit    = 2,
    pDigit      = 3
  )
  # Extract exact plotted runningScore peak directly from ap[[1]] data
  rs_vec <- ap[[1]]$data$runningScore
  pk_plot  <- rs_vec[which.max(abs(rs_vec))]
  pk_tsv   <- gh$ES[gh$pathway == pw][1]
  pk_curve <- max(gc_df$running_es[gc_df$pathway == pw])
  plot_peaks[idx]  <<- pk_plot
  frozen_es[idx]   <<- pk_tsv
  curve_peaks[idx] <<- pk_curve
  cat(sprintf("[FIG3O PEAK AUDIT] %-42s plot=%.10f tsv=%.10f curve=%.10f | diff_tsv=%.2e diff_curve=%.2e\n",
              pw, pk_plot, pk_tsv, pk_curve, abs(pk_plot - pk_tsv), abs(pk_plot - pk_curve)))

  ap[[1]] <- ap[[1]] +
    ggplot2::ggtitle(unname(pw_map[pw])) +
    ggplot2::theme(
      plot.title   = ggplot2::element_text(size = 7.8, face = "bold", hjust = 0.5, colour = TOKEN_INK_PRIMARY, margin = ggplot2::margin(b = 2)),
      axis.title.y = ggplot2::element_text(size = 6.8, face = "plain", colour = TOKEN_INK_PRIMARY)
    )
  ap[[2]] <- ap[[2]] +
    ggplot2::theme(
      axis.title.x = ggplot2::element_text(size = 6.4, face = "plain", colour = TOKEN_INK_PRIMARY, margin = ggplot2::margin(t = 2))
    )
  ggplotify::as.ggplot(ap) + ggplot2::theme(plot.margin = ggplot2::margin(2, 2, 2, 2))
})

stopifnot(
  max(abs(plot_peaks - frozen_es))   < 1e-10,
  max(abs(plot_peaks - curve_peaks)) < 1e-10
)

p_O <- (plots4[[1]] | plots4[[2]]) / (plots4[[3]] | plots4[[4]])
export_panel_ggplot(p_O, "fig03", "O", width_in = 4.90, height_in = 4.60, dpi = 300L)
rm(list = ls()); gc()
