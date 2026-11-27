#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel A (Atomic Panel Script · Round 2/2 BLOCKER 2 Fix)
# Native Package: ComplexHeatmap::Heatmap (L2) — Exact Frozen Step 03 MP1..MP8
#                 White-Gap Split Blocks + Diagonal Frames + Flush MP Card + Far-Right Legends
# Physical Size : 8.60 x 4.70 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig02", "fig02_helpers.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ComplexHeatmap)
  library(circlize)
  library(ggplot2)
  library(cowplot)
  library(grid)
})

mp_sim_raw <- utils::read.delim(file.path(DATA_DIR, "fig02", "fig02_mp_similarity.tsv"),
                                row.names = 1, check.names = FALSE, stringsAsFactors = FALSE)
mp_comp    <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_mp_composition.tsv"), data.table = FALSE)
mp_genes   <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_mp_genes.tsv"), data.table = FALSE)

sim_mat <- as.matrix(mp_sim_raw)
storage.mode(sim_mat) <- "numeric"
common_mp <- intersect(rownames(sim_mat), colnames(sim_mat))
stopifnot(length(common_mp) == 117L)
sim_mat <- sim_mat[common_mp, common_mp, drop = FALSE]
sim_mat[is.na(sim_mat)] <- 0
sim_mat <- (sim_mat + t(sim_mat)) / 2
diag(sim_mat) <- 1
assert_matrix_nonconstant(sim_mat, "Fig2A similarity")

# Reproduce exact Step 03 GeneNMF::getMetaPrograms partition on Jdist = as.dist(1 - J)
# and recover the unique 1:1 bijective MP1..MP8 labels from frozen fig02_mp_composition.tsv!
d_mat  <- stats::as.dist(1 - sim_mat)
hc_mp  <- stats::hclust(d_mat, method = "ward.D2")
raw_cl <- stats::cutree(hc_mp, k = 8)
pts    <- sub("\\.k[0-9]+\\.[0-9]+$", "", rownames(sim_mat))
pt_ord <- c("Patient 01", "Patient 02", "Patient 03")

frozen_sigs <- vapply(paste0("MP", 1:8), function(mp) {
  sub <- mp_comp[mp_comp$metaprogram == mp, ]
  cnts <- vapply(pt_ord, function(p) {
    v <- sub$similarity[sub$program == p]
    if (length(v) == 0L) 0L else as.integer(v[1])
  }, integer(1))
  paste(cnts, collapse = "|")
}, character(1))
stopifnot(length(unique(frozen_sigs)) == 8L)

raw_sigs <- vapply(1:8, function(k) {
  idx <- which(raw_cl == k)
  cnts <- vapply(pt_ord, function(p) sum(pts[idx] == p), integer(1))
  paste(cnts, collapse = "|")
}, character(1))

cl_to_mp <- names(frozen_sigs)[match(raw_sigs, frozen_sigs)]
stopifnot(!any(is.na(cl_to_mp)), length(unique(cl_to_mp)) == 8L)
mp_true <- cl_to_mp[raw_cl]

# Hard assertions proving MP8 = P02 (16 programs) and MP6 = P03 (8 programs), 100% matching Step 03!
stopifnot(
  sum(mp_true == "MP8") == 16L,
  sum(mp_true == "MP8" & pts == "Patient 02") == 16L,
  sum(mp_true == "MP6") == 8L,
  sum(mp_true == "MP6" & pts == "Patient 03") == 8L
)
for (mp in paste0("MP", 1:8)) {
  obs_sig <- paste(vapply(pt_ord, function(p) sum(mp_true == mp & pts == p), integer(1)), collapse = "|")
  stopifnot(obs_sig == frozen_sigs[[mp]])
}
cat("[VERIFY fig02_A] Bijective Step 03 MP1..MP8 mapping verified: MP8=P02(16), MP6=P03(8), 8/8 exact.\n")

mp_factor <- factor(mp_true, levels = paste0("MP", 1:8))

col_sim <- circlize::colorRamp2(
  c(0, 0.25, 0.55, 0.85, 1.0),
  c("#F8F8F6", "#B6D2E6", "#588BC0", "#2A548E", "#0C2B54")
)

ha_top <- ComplexHeatmap::HeatmapAnnotation(
  MP = mp_factor,
  col = list(MP = W2_PAL_FIG2_MP),
  show_legend = FALSE, show_annotation_name = FALSE,
  simple_anno_size = grid::unit(3.0, "mm")
)
ha_left <- ComplexHeatmap::rowAnnotation(
  MP = mp_factor,
  col = list(MP = W2_PAL_FIG2_MP),
  show_legend = FALSE, show_annotation_name = FALSE,
  simple_anno_size = grid::unit(3.0, "mm")
)

# White-gap grouped blocks (MP1..MP8 top-to-bottom) matching flush-right 8-row MP card 1:1!
ht_2a <- ComplexHeatmap::Heatmap(
  sim_mat,
  name = "Similarity",
  col = col_sim,
  row_split = mp_factor,
  column_split = mp_factor,
  cluster_rows = TRUE,
  cluster_columns = TRUE,
  cluster_row_slices = FALSE,
  cluster_column_slices = FALSE,
  row_title = NULL,
  column_title = NULL,
  row_gap = grid::unit(0.8, "mm"),
  column_gap = grid::unit(0.8, "mm"),
  show_row_names = FALSE,
  show_column_names = FALSE,
  show_heatmap_legend = FALSE,
  row_dend_width = grid::unit(8.5, "mm"),
  column_dend_height = grid::unit(8.5, "mm"),
  border = FALSE,
  top_annotation = ha_top,
  left_annotation = ha_left,
  use_raster = TRUE, raster_quality = 2
)

# Draw left heatmap + diagonal frames, middle flush MP card, and far-right legends in strict non-overlapping viewports!
mp_card <- mp_genes %>%
  dplyr::group_by(metaprogram) %>%
  dplyr::arrange(rank) %>%
  dplyr::summarise(genes = paste(head(gene, 6), collapse = ", "), .groups = "drop") %>%
  dplyr::mutate(
    metaprogram = factor(metaprogram, levels = paste0("MP", 8:1)),
    y_idx  = as.integer(metaprogram),
    is_mp8 = metaprogram == "MP8",
    hdr    = paste0(as.character(metaprogram), ifelse(is_mp8, ": Cell Migration & Invasion (Stemness)", ""))
  )

note_mp8 <- paste0("De novo MP8 (35 genes) shares 17/37 genes with paper MP8 signature used in B", intToUtf8(0x2013L), "E.")

p_card <- ggplot2::ggplot(mp_card, ggplot2::aes(y = y_idx)) +
  ggplot2::geom_hline(yintercept = seq(0.5, 8.5, by = 1), linetype = "dashed", colour = "#888E96", linewidth = 0.35) +
  ggplot2::geom_text(
    ggplot2::aes(x = 0.02, y = y_idx + 0.17, label = hdr, colour = ifelse(is_mp8, "#AD002B", TOKEN_INK_PRIMARY)),
    hjust = 0, size = 2.50, fontface = "bold"
  ) +
  ggplot2::geom_text(
    ggplot2::aes(x = 0.02, y = y_idx - 0.17, label = genes, colour = ifelse(is_mp8, "#AD002B", "#222222")),
    hjust = 0, size = 2.25, fontface = "italic"
  ) +
  ggplot2::scale_colour_identity() +
  ggplot2::scale_x_continuous(limits = c(0, 1.0), expand = c(0, 0)) +
  ggplot2::scale_y_continuous(limits = c(0.42, 8.55), expand = c(0, 0)) +
  ggplot2::theme_void(base_size = 8.0, base_family = TOKEN_FONT_FAMILY) +
  ggplot2::theme(
    legend.position = "none",
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin     = ggplot2::margin(36, 4, 6, 2)
  )

lgd_sim <- ComplexHeatmap::Legend(
  col_fun       = col_sim,
  title         = "Similarity",
  at            = c(0.2, 0.4, 0.6, 0.8, 1.0),
  title_gp      = grid::gpar(fontsize = 7.8, fontface = "bold", col = TOKEN_INK_PRIMARY),
  labels_gp     = grid::gpar(fontsize = 6.8, col = TOKEN_INK_PRIMARY),
  legend_height = grid::unit(3.0, "cm"),
  grid_width    = grid::unit(3.6, "mm"),
  border        = TOKEN_BORDER_BLACK
)
lgd_mp <- ComplexHeatmap::Legend(
  labels      = paste0("MP", 1:8),
  title       = "Meta Program",
  legend_gp   = grid::gpar(fill = unname(W2_PAL_FIG2_MP[paste0("MP", 1:8)]), col = NA),
  title_gp    = grid::gpar(fontsize = 7.8, fontface = "bold", col = TOKEN_INK_PRIMARY),
  labels_gp   = grid::gpar(fontsize = 6.8, col = TOKEN_INK_PRIMARY),
  grid_height = grid::unit(3.2, "mm"),
  grid_width  = grid::unit(3.2, "mm")
)
lgd_pack <- ComplexHeatmap::packLegend(lgd_sim, lgd_mp, direction = "vertical", gap = grid::unit(5, "mm"))

draw_fig02_A <- function() {
  grid::grid.rect(gp = grid::gpar(fill = "white", col = NA))
  # Column 1 [0.00 .. 0.47]: Split Heatmap + 8 Diagonal Frames
  grid::pushViewport(grid::viewport(x = 0.00, y = 0.0, width = 0.47, height = 1.0, just = c("left", "bottom")))
  ComplexHeatmap::draw(ht_2a, newpage = FALSE, padding = grid::unit(c(6, 2, 4, 1), "mm"))
  for (k in 1:8) {
    ComplexHeatmap::decorate_heatmap_body("Similarity", {
      grid::grid.rect(gp = grid::gpar(
        fill = NA,
        col  = if (k == 8L) "#AD002B" else TOKEN_BORDER_BLACK,
        lwd  = if (k == 8L) 1.55 else 0.85
      ))
    }, row_slice = k, column_slice = k)
  }
  grid::popViewport()

  # Column 2 [0.47 .. 0.86]: Flush-Right 8-Row MP Dashed Gene Card
  grid::pushViewport(grid::viewport(x = 0.47, y = 0.0, width = 0.39, height = 1.0, just = c("left", "bottom")))
  print(p_card, newpage = FALSE)
  grid::popViewport()

  # Column 3 [0.86 .. 1.00]: Far-Right Stacked Similarity + Meta Program Legends
  grid::pushViewport(grid::viewport(x = 0.86, y = 0.0, width = 0.14, height = 1.0, just = c("left", "bottom")))
  ComplexHeatmap::draw(lgd_pack, x = grid::unit(0.10, "npc"), y = grid::unit(0.50, "npc"), just = c("left", "center"))
  grid::popViewport()
}

export_panel_draw(draw_fig02_A, "fig02", "A", width_in = 8.60, height_in = 4.70, dpi = 300L)
rm(list = ls()); gc()
