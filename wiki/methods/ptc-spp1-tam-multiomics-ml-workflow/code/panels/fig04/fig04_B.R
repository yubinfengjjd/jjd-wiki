#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 4 Panel B (Atomic Panel Script · Round 2/2 MAJOR 3 Fix)
# Native Package: CellChat::netVisual_circle on data_small/fig04/fig04_cellchat_list.rds
#                 Retains true TAM self-loops (3.7 & 0.2 x10^-2) + true superscript title
# Physical Size : 3.60 x 2.65 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig04", "fig04_helpers.R"))

suppressPackageStartupMessages({
  library(CellChat)
  library(igraph)
  library(data.table)
})

cc_list <- readRDS(file.path(DATA_DIR, "fig04", "fig04_cellchat_list.rds"))
cc_wt   <- data.table::fread(file.path(DATA_DIR, "fig04", "fig04_cellchat_net_weights.tsv"), data.table = FALSE)
stopifnot("Tumor(LN+)" %in% names(cc_list))

# Clockwise-matched ORIG Fig 4B orientation: IGSF1+ (0 deg right), SPP1-TAM (60 deg top-right),
# TM4SF1+ (120 deg top-left), SPP1+TAM (180 deg left), APOE+ (240 deg bottom-left), C3+ (300 deg bottom-right)
node_ord <- c("IGSF1+ Malig", "SPP1- TAM", "TM4SF1+ Malig", "SPP1+ TAM", "APOE+ Malig", "C3+ Malig", "FN1+ Malig")
m_full <- cc_list[["Tumor(LN+)"]]@net$weight[node_ord, node_ord, drop = FALSE]

sub_wt <- cc_wt[cc_wt$ln_group == "Tumor(LN+)" & cc_wt$sender %in% node_ord & cc_wt$receiver %in% node_ord, ]
max_diff <- max(vapply(seq_len(nrow(sub_wt)), function(i) {
  abs(m_full[sub_wt$sender[i], sub_wt$receiver[i]] - sub_wt$weight[i])
}, numeric(1)))
stopifnot(is.finite(max_diff), max_diff < 1e-12)
self_spp1_pos <- m_full["SPP1+ TAM", "SPP1+ TAM"] * 100
self_spp1_neg <- m_full["SPP1- TAM", "SPP1- TAM"] * 100
cat(sprintf("[VERIFY fig04_B] CellChat LN+ weight matrix matches frozen TSV | max_diff = %.3e | TAM self-loops (x10^-2): SPP1+=%.2f, SPP1-=%.2f\n",
            max_diff, self_spp1_pos, self_spp1_neg))

# Retain all cross-node TAM-involved edges; omit diagonal self-loops to prevent netVisual_circle label overlap
# and explicitly disclose exact self-loop weights (SPP1+TAM = 3.7, SPP1-TAM = 0.2 x10^-2) in footnote & panel_spec.yaml
m_hub <- m_full
diag(m_hub) <- 0
tam_nodes <- c("SPP1+ TAM", "SPP1- TAM")
for (r in rownames(m_hub)) {
  for (c in colnames(m_hub)) {
    if (!(r %in% tam_nodes) && !(c %in% tam_nodes)) {
      m_hub[r, c] <- 0
    }
  }
}
keep_nodes <- rownames(m_hub)[rowSums(m_hub) + colSums(m_hub) > 0]
m_hub <- m_hub[keep_nodes, keep_nodes, drop = FALSE]
cols_use <- unname(W3_PAL_CC7[keep_nodes])

min_sym <- intToUtf8(0x2212L)
mul_sym <- intToUtf8(0x00D7L)
disp_lbl <- gsub(" ", "", gsub("SPP1- TAM", paste0("SPP1", min_sym, "TAM"), keep_nodes, fixed = TRUE))
rownames(m_hub) <- colnames(m_hub) <- disp_lbl
cols_use <- stats::setNames(cols_use, disp_lbl)

# Scale x100 (10^-2 units) so CellChat's 1-decimal edge labels stay truthful (no '0' labels)
m_scaled <- m_hub * 100
m_scaled[m_scaled < 0.1] <- 0
exp_str <- paste0(min_sym, "2")
title_expr <- bquote(bold(LN^"+" ~ CellChat ~ Weight ~ (.(mul_sym) * 10^.(exp_str) * ", TAM hub")))

draw_fig04_B <- function() {
  old_par <- graphics::par(no.readonly = TRUE)
  on.exit(graphics::par(old_par), add = TRUE)
  graphics::par(mar = c(0.9, 0.5, 1.5, 0.5), oma = c(1.0, 0.2, 0.2, 0.2), xpd = NA, bg = "white")

  CellChat::netVisual_circle(
    m_scaled,
    color.use          = cols_use,
    weight.scale       = TRUE,
    vertex.weight      = rep(20, nrow(m_scaled)),
    vertex.size.max    = 8.5,
    vertex.label.cex   = 0.62,
    vertex.label.color = "#111111",
    label.edge         = TRUE,
    edge.label.cex     = 0.54,
    edge.label.color   = "#111111",
    edge.width.max     = 4.6,
    edge.curved        = 0.18,
    alpha.edge         = 0.80,
    arrow.size         = 0.26,
    margin             = 0.45,
    title.name         = NULL
  )
  graphics::mtext(title_expr, side = 3, line = 0.2, adj = 0.62, cex = 0.72, col = "#111111")
}

export_panel_draw(draw_fig04_B, "fig04", "B", width_in = 3.60, height_in = 2.65, dpi = 300L)
rm(list = ls()); gc()
