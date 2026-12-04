#!/usr/bin/env Rscript
# Fig 7K: Native circlize 90-degree quarter-arc multi-track Ro/e comparison (CNBP+ mac, CD56+CD16- NK, RGS10+ T across AS, OA, PsA, RA)
# Enlarged to 78%-88% active canvas occupancy with bottom-left radial scale ruler matching Original Fig 7K 1:1.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(circlize)
})

root <- resolve_paper_root()
roe_all <- readRDS(file.path(root, "data_small", "roe_tables.rds"))
roe_mye <- roe_all$Synovium_Myeloid$roe
roe_tnk <- roe_all$Synovium_TNK$roe

dis_ord <- c("AS", "OA", "PsA", "RA")
v_mac <- as.numeric(roe_mye[dis_ord, "SynMye_4"])
v_nk  <- as.numeric(roe_tnk[dis_ord, "SynTNK_4"])
v_rgs <- as.numeric(roe_tnk[dis_ord, "SynTNK_2"])

x_pos <- seq_along(dis_ord)
dis_cols <- c("#F0B9B3", "#6F8EC0", "#B6CE82", "#5D9E6C")

draw_fn <- function() {
  op <- par(mar = c(0.15, 0.15, 0.20, 0.15), family = JTM_FONT)
  on.exit({ circlize::circos.clear(); par(op) }, add = TRUE)

  circlize::circos.clear()
  circlize::circos.par(
    start.degree = 180,
    clock.wise = TRUE,
    canvas.xlim = c(-1.12, 0.38),
    canvas.ylim = c(-0.25, 1.13),
    cell.padding = c(0.03, 0.04, 0.03, 0.04),
    track.margin = c(0.018, 0.018),
    gap.after = 270
  )
  circlize::circos.initialize(factors = factor("S1"), xlim = c(0.4, 4.6))

  # Unified common numeric R(o/e) scale across all 3 tracks (max observed = 4.9617 in OA SynTNK_4)
  ymax_common <- 5.2
  y_ticks     <- c(0, 2.5, 5)
  y_labels    <- c("0", "2.5", "5")

  # Track 1 (outer): CNBP+ mac Ro/e + disease labels + true track-coordinate circlize y-axis
  circlize::circos.track(
    ylim = c(0, ymax_common), track.height = 0.23, bg.border = "#222222", bg.lwd = 0.85,
    panel.fun = function(x, y) {
      circlize::circos.lines(x_pos, v_mac, col = "#C8A94E", lwd = 2.0)
      circlize::circos.points(x_pos, v_mac, pch = 21, cex = 1.10, bg = dis_cols, col = "#222222")
      for (i in seq_along(dis_ord)) {
        circlize::circos.text(x_pos[i], ymax_common * 1.44, dis_ord[i], facing = "bending.inside",
                              niceFacing = TRUE, cex = 0.84, font = 2, col = "#111111")
      }
      circlize::circos.text(4.78, ymax_common * 0.50, "CNBP\u207A mac", facing = "downward",
                            adj = c(0, 0.5), cex = 0.78, font = 2, col = "#111111")
      circlize::circos.yaxis(
        side = "left", at = y_ticks, labels = y_labels,
        labels.cex = 0.56, labels.font = 2, col = "#111111", lwd = 0.75,
        tick.length = circlize::convert_x(1.3, "mm")
      )
    }
  )

  # Track 2 (middle): CD56+CD16- NK Ro/e + true track-coordinate circlize y-axis
  circlize::circos.track(
    ylim = c(0, ymax_common), track.height = 0.23, bg.border = "#222222", bg.lwd = 0.85,
    panel.fun = function(x, y) {
      circlize::circos.rect(x_pos - 0.24, 0, x_pos + 0.24, v_nk,
                            col = dis_cols, border = "#222222", lwd = 0.55)
      circlize::circos.text(4.78, ymax_common * 0.50, "CD56\u207ACD16\u207B NK", facing = "downward",
                            adj = c(0, 0.5), cex = 0.74, font = 2, col = "#111111")
      circlize::circos.yaxis(
        side = "left", at = y_ticks, labels = y_labels,
        labels.cex = 0.56, labels.font = 2, col = "#111111", lwd = 0.75,
        tick.length = circlize::convert_x(1.3, "mm")
      )
    }
  )

  # Track 3 (inner): RGS10+ T Ro/e + true track-coordinate circlize y-axis
  circlize::circos.track(
    ylim = c(0, ymax_common), track.height = 0.23, bg.border = "#222222", bg.lwd = 0.85,
    panel.fun = function(x, y) {
      circlize::circos.lines(x_pos, v_rgs, col = "#6B98C4", lwd = 2.0)
      circlize::circos.points(x_pos, v_rgs, pch = 21, cex = 1.05, bg = dis_cols, col = "#222222")
      circlize::circos.text(4.78, ymax_common * 0.50, "RGS10\u207A T", facing = "downward",
                            adj = c(0, 0.5), cex = 0.78, font = 2, col = "#111111")
      circlize::circos.yaxis(
        side = "left", at = y_ticks, labels = y_labels,
        labels.cex = 0.56, labels.font = 2, col = "#111111", lwd = 0.75,
        tick.length = circlize::convert_x(1.3, "mm")
      )
    }
  )

  # Clean axis title centered below true circlize::circos.yaxis radial ticks
  text(-0.62, -0.175, "Common Disease R(o/e) scale (0\u20135)", cex = 0.76, font = 2, col = "#111111")
}

save_panel_pdf_png(NULL, "fig07", "K", width_in = 3.35, height_in = 2.55, draw_fn = draw_fn)
