#!/usr/bin/env Rscript
# Fig 2M (Plan A Full Backfill): Native circlize horseshoe ring with ALL 6 EXACT ORIGINAL PAPER TFs
# (IKZF3, BCL11B, TCF7L2, TBX21, MYBL1, PITX2) verified in s9_tf_extended_viper.tsv + dorothea_viper_nes.rds
# and official dorothea::dorothea_hs (A-E) targets mapped to the 5 original Fig 2M T-cell activation GO-BP pathways!
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(circlize)
  library(dorothea)
  library(data.table)
  library(msigdbr)
})

root <- resolve_paper_root()
ext <- fread(file.path(root, "data_small", "s9_tf_extended_viper.tsv"))
dv  <- readRDS(file.path(root, "data_small", "dorothea_viper_nes.rds"))

# Verify all 6 original paper TFs exist in frozen extended + core VIPER matrices
orig6_tfs <- c("IKZF3", "BCL11B", "TCF7L2", "TBX21", "MYBL1", "PITX2")
avail_tfs <- union(unique(ext[compartment == "PB_Myeloid", tf]), rownames(dv$PB_Myeloid$tf_cluster_means))
stopifnot(all(orig6_tfs %in% avail_tfs))

data("dorothea_hs", package = "dorothea")
reg_sub <- dorothea_hs[dorothea_hs$tf %in% orig6_tfs & dorothea_hs$confidence %in% c("A", "B", "C", "D", "E"), ]

# Exact 5 original Fig 2M GO-BP pathways from official MSigDB C5:GO:BP
go_df <- msigdbr::msigdbr(species = "Homo sapiens", collection = "C5", subcollection = "GO:BP")
pw_ids <- c(
  "GOBP_REGULATION_OF_T_CELL_ACTIVATION",
  "GOBP_T_CELL_ACTIVATION",
  "GOBP_POSITIVE_REGULATION_OF_CELL_CELL_ADHESION",
  "GOBP_POSITIVE_REGULATION_OF_LEUKOCYTE_CELL_CELL_ADHESION",
  "GOBP_T_CELL_RECEPTOR_SIGNALING_PATHWAY"
)
pw_labels <- c(
  "Regulation of T cell activation",
  "T cell activation",
  "Positive regulation of cell-cell adhesion",
  "Positive reg. of leukocyte cell-cell adhesion",
  "T cell receptor signaling pathway"
)
pw_sets <- lapply(pw_ids, function(id) unique(go_df$gene_symbol[go_df$gs_name == id]))
names(pw_sets) <- pw_labels
stopifnot(all(vapply(pw_sets, length, integer(1)) > 10L))

# Select 20 real target genes regulated by the 6 original TFs with highest multi-pathway & multi-TF membership
cand_genes <- unique(reg_sub$target)
pw_hits <- vapply(cand_genes, function(g) sum(vapply(pw_sets, function(s) g %in% s, logical(1))), integer(1))
tf_hits <- vapply(cand_genes, function(g) length(unique(reg_sub$tf[reg_sub$target == g])), integer(1))
keep_c  <- cand_genes[pw_hits >= 1L]
score_g <- pw_hits[keep_c] * 3 + tf_hits[keep_c] * 2
genes20 <- names(sort(score_g, decreasing = TRUE))[seq_len(min(20L, length(keep_c)))]
prim_tf <- vapply(genes20, function(g) reg_sub$tf[reg_sub$target == g][1], character(1))
genes20 <- genes20[order(match(prim_tf, orig6_tfs), genes20)]

tf_cols <- setNames(c("#F5E38B", "#C5D99F", "#7294C9", "#D93B3B", "#E6B2D2", "#EB7A34"), orig6_tfs)
pw_cols <- setNames(c("#5F8BB5", "#76B78A", "#9CC2D9", "#C5DC9E", "#B6CF6E"), pw_labels)

tf_mat <- sapply(genes20, function(g) orig6_tfs %in% reg_sub$tf[reg_sub$target == g])
rownames(tf_mat) <- orig6_tfs
pw_mat <- sapply(genes20, function(g) vapply(pw_sets, function(s) g %in% s, logical(1)))
rownames(pw_mat) <- pw_labels

draw_fn <- function() {
  par(mar = c(0.2, 0.2, 0.2, 0.2), family = JTM_FONT, bg = "white")
  circos.clear()
  n_g <- length(genes20)
  circos.par(
    start.degree = 185,
    gap.after = c(rep(1.3, n_g - 1L), 165),
    track.margin = c(0.008, 0.008),
    cell.padding = c(0, 0, 0, 0),
    canvas.xlim = c(-1.18, 1.18),
    canvas.ylim = c(-0.28, 1.18)
  )
  circos.initialize(factors = factor(genes20, levels = genes20), xlim = c(0, 1))

  circos.track(ylim = c(0, 1), track.height = 0.08, bg.border = NA, panel.fun = function(x, y) {
    g <- CELL_META$sector.index
    circos.text(0.5, 0.15, g, facing = "clockwise", niceFacing = TRUE,
                adj = c(0, 0.5), cex = 0.64, font = 2, col = "#111111", family = JTM_FONT)
  })

  circos.track(ylim = c(0, length(orig6_tfs)), track.height = 0.24, bg.border = "#222222", bg.lwd = 0.55,
               panel.fun = function(x, y) {
    g <- CELL_META$sector.index
    for (k in seq_along(orig6_tfs)) {
      hit <- tf_mat[k, g]
      fill_c <- if (hit) tf_cols[k] else "white"
      circos.rect(0.08, k - 0.88, 0.92, k - 0.12, col = fill_c, border = if (hit) "#333333" else "#DDDDDD", lwd = 0.35)
    }
  })

  circos.track(ylim = c(0, length(pw_labels)), track.height = 0.14, bg.border = "#222222", bg.lwd = 0.55,
               panel.fun = function(x, y) {
    g <- CELL_META$sector.index
    for (k in seq_along(pw_labels)) {
      hit <- pw_mat[k, g]
      fill_c <- if (hit) pw_cols[k] else "white"
      circos.rect(0.08, k - 0.88, 0.92, k - 0.12, col = fill_c, border = if (hit) "#333333" else "#E5E5E5", lwd = 0.30)
    }
  })
  circos.clear()

  legend(x = 0, y = 0.28, xjust = 0.5, yjust = 0.5,
         legend = orig6_tfs, fill = unname(tf_cols), border = "#333333",
         ncol = 3, title = "TF", title.adj = 0.05,
         cex = 0.54, text.font = 2, box.lwd = 0.65, box.col = "#222222", bg = "white",
         x.intersp = 0.45, y.intersp = 0.92)
  legend(x = 0, y = -0.05, xjust = 0.5, yjust = 0.5,
         legend = pw_labels, fill = unname(pw_cols), border = "#333333",
         ncol = 1, title = "Pathway", title.adj = 0.04,
         cex = 0.50, text.font = 2, box.lwd = 0.65, box.col = "#222222", bg = "white",
         x.intersp = 0.45, y.intersp = 0.86)
}

save_panel_pdf_png(NULL, "fig02", "M", width_in = 4.95, height_in = 3.30, draw_fn = draw_fn)
