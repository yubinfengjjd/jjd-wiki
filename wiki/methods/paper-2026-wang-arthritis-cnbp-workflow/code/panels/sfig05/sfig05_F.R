#!/usr/bin/env Rscript
# SFig 5F: Native ComplexHeatmap::UpSet of 5-cohort binomial GLM risk genes (s12_glm_risk_genes.tsv, is_risk_p05 == TRUE)
# Post-fit EPV (8/11/15/16/43) & GSE25101 1-row separation transparently disclosed in runs/sfig05_notes.md.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ComplexHeatmap)
  library(grid)
})

root <- resolve_paper_root()
gl <- fread(file.path(root, "data_small", "s12_glm_risk_genes.tsv"))
gl[, cohort_lbl := ifelse(dataset == "GSE93272", "GSE93272_RA",
                   ifelse(dataset == "GSE25101", "GSE25101_AS",
                   ifelse(dataset == "GSE15573", "GSE15573_RA",
                   ifelse(condition == "AS_PB_RNAseq", "GSE117769_AS", "GSE117769_PsA"))))]

set_ord <- c("GSE117769_PsA", "GSE117769_AS", "GSE15573_RA", "GSE25101_AS", "GSE93272_RA")
lt <- lapply(set_ord, function(s) unique(gl[cohort_lbl == s & is_risk_p05 == TRUE]$gene))
names(lt) <- set_ord

cm <- ComplexHeatmap::make_comb_mat(lt, mode = "distinct")
# Keep top 12 intersections by size descending matching SFig 5F clean readability
cs_all <- ComplexHeatmap::comb_size(cm)
keep_ord <- order(cs_all, decreasing = TRUE)
if (length(keep_ord) > 12L) keep_ord <- keep_ord[seq_len(12L)]
cm <- cm[, keep_ord]

cs <- ComplexHeatmap::comb_size(cm)
ss <- ComplexHeatmap::set_size(cm)
set_cols <- c("GSE117769_PsA" = "#F5DC93", "GSE117769_AS" = "#B5BBD9",
              "GSE15573_RA" = "#C5C99E", "GSE25101_AS" = "#E39B9A", "GSE93272_RA" = "#9DC99E")

ht <- ComplexHeatmap::UpSet(
  cm,
  set_order = set_ord,
  comb_order = seq_len(ncol(cm)),
  pt_size = grid::unit(2.4, "mm"),
  lwd = 1.1,
  comb_col = "#555555",
  bg_col = c("#F7F7F7", "#FFFFFF"),
  bg_pt_col = "#D8D8D8",
  row_names_side = "left",
  row_names_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.0, col = "#111111"),
  top_annotation = ComplexHeatmap::upset_top_annotation(
    cm,
    bar_width = 0.62,
    gp = grid::gpar(fill = "#B5C8E2", col = NA),
    add_numbers = TRUE,
    numbers_rot = 45,
    numbers_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 6.8, col = "#111111"),
    annotation_name_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.6),
    axis_param = list(gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 6.8))
  ),
  left_annotation = ComplexHeatmap::upset_left_annotation(
    cm,
    width = grid::unit(14, "mm"),
    gp = grid::gpar(fill = unname(set_cols[set_ord]), col = NA),
    axis_param = list(gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 6.4)),
    annotation_name_gp = grid::gpar(fontfamily = JTM_FONT, fontface = "bold", fontsize = 7.2)
  ),
  right_annotation = NULL
)

draw_fn <- function() {
  ComplexHeatmap::draw(ht, padding = grid::unit(c(4, 2, 4, 4), "mm"))
}

save_panel_pdf_png(NULL, "sfig05", "F", width_in = 3.40, height_in = 4.40, draw_fn = draw_fn)
