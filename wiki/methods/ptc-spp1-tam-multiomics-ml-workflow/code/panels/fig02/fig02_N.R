#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel N (Atomic Panel Script · Round 2/2 MAJOR 5 Fix)
# Native Package: irGSEA::irGSEA.bubble (L2) on data_small/fig02/fig02_irgsea_cancersea.rds
#                 Explicitly marks 56 untested/no-RRA-record directional cells as 'x'
# Physical Size : 4.90 x 3.75 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(irGSEA)
  library(ggplot2)
  library(gtable)
  library(grid)
})

cs_obj <- readRDS(file.path(DATA_DIR, "fig02", "fig02_irgsea_cancersea.rds"))
stopifnot(is.list(cs_obj), "RRA" %in% names(cs_obj), nrow(cs_obj$RRA) == 84L)

mal_ord  <- c("APOE+ Malig", "C3+ Malig", "FN1+ Malig", "IGSF1+ Malig", "TM4SF1+ Malig")
path_ord <- sort(unique(as.character(cs_obj$RRA$Name)))
cell_ord <- as.vector(rbind(paste0(mal_ord, "_down"), paste0(mal_ord, "_up")))
stopifnot(length(path_ord) == 14L, length(cell_ord) == 10L)

n_nom      <- sum(cs_obj$RRA$pvalue < 0.05, na.rm = TRUE)
n_fdr      <- sum(cs_obj$RRA$padj_BH < 0.05, na.rm = TRUE)
n_tests    <- nrow(cs_obj$RRA)
n_untested <- length(path_ord) * length(cell_ord) - n_tests
stopifnot(n_nom == 10L, n_fdr == 6L, n_tests == 84L, n_untested == 56L)

tested_keys <- paste(as.character(cs_obj$RRA$Name),
                     paste(as.character(cs_obj$RRA$cluster), as.character(cs_obj$RRA$direction), sep = "_"),
                     sep = "||")

p_bub <- irGSEA::irGSEA.bubble(
  object             = cs_obj,
  method             = "RRA",
  top                = 50,
  cluster.color      = unname(W2_PAL_EPI_SUBTYPE[mal_ord]),
  direction.color    = c("#3B6BA5", "#DE2D26"),
  significance.color = c("#A8DEE0", "#F8766D"),
  cluster_rows       = FALSE,
  cluster.levels     = mal_ord
)

# Surgically mark the 56 untested directional cells (filled as ">=0.05" by irGSEA.bubble) as faint grey 'x'
# directly inside the native 140-point geom_point grob (exact 1:1 coordinate match)!
n_marked_untested <- 0L
mark_untested_points <- function(g) {
  if (inherits(g, "points") && length(g$x) == 140L) {
    xv <- as.numeric(g$x)
    yv <- as.numeric(g$y)
    ux <- sort(unique(round(xv, 6)))
    uy <- sort(unique(round(yv, 6)))
    stopifnot(length(ux) == 10L, length(uy) == 14L)
    ix <- match(round(xv, 6), ux)
    iy <- match(round(yv, 6), uy)
    pt_keys <- paste(path_ord[iy], cell_ord[ix], sep = "||")
    is_untested <- !(pt_keys %in% tested_keys)
    stopifnot(sum(is_untested) == 56L)

    # Expand pch / col / fill / fontsize cleanly across all 140 points
    pch_vec <- rep(if (length(g$pch) == 1L) g$pch else 19L, 140L)
    if (length(g$pch) == 140L) pch_vec <- g$pch
    col_vec <- rep(if (length(g$gp$col) == 1L) g$gp$col else "#A8DEE0", 140L)
    if (length(g$gp$col) == 140L) col_vec <- g$gp$col
    # Guard: never overwrite a significant coral point!
    stopifnot(!any(grepl("F8766D", col_vec[is_untested], ignore.case = TRUE)))

    pch_vec[is_untested] <- 4L
    col_vec[is_untested] <- "#B2BAC2"
    g$pch    <- pch_vec
    g$gp$col <- col_vec
    if (!is.null(g$gp$fill) && length(g$gp$fill) == 140L) {
      g$gp$fill[is_untested] <- NA
    }
    if (!is.null(g$gp$fontsize) && length(g$gp$fontsize) == 140L) {
      g$gp$fontsize[is_untested] <- 4.8
    }
    if (!is.null(g$gp$lwd)) {
      lwd_vec <- if (length(g$gp$lwd) == 140L) g$gp$lwd else rep(g$gp$lwd[1], 140L)
      lwd_vec[is_untested] <- 0.55
      g$gp$lwd <- lwd_vec
    }
    n_marked_untested <<- sum(is_untested)
    return(g)
  }
  if (inherits(g, "gtable") && !is.null(g$grobs)) {
    g$grobs <- lapply(g$grobs, mark_untested_points)
  } else if (inherits(g, "gTree") && !is.null(g$children)) {
    for (nm in names(g$children)) g$children[[nm]] <- mark_untested_points(g$children[[nm]])
  }
  g
}

# Reflow irGSEA.bubble's 4 stacked right legends into a compact 2x2 grid + explicit untested key
reflow_guides_2col <- function(g) {
  if (inherits(g, "gtable")) {
    gb_idx <- which(g$layout$name == "guide-box")
    if (length(gb_idx) == 1 && inherits(g$grobs[[gb_idx]], "gtable")) {
      gb <- g$grobs[[gb_idx]]
      gs <- gb$grobs[gb$layout$name == "guides"]
      if (length(gs) == 4) {
        # Compact extra key distinguishing 'x' untested directional cells from tested p >= 0.05 dots
        untested_key <- grid::grobTree(
          grid::pointsGrob(x = grid::unit(3.2, "mm"), y = grid::unit(0.5, "npc"),
                           pch = 4L, size = grid::unit(2.0, "mm"),
                           gp = grid::gpar(col = "#9DA6B0", lwd = 0.8)),
          grid::textGrob("untested / no\nRRA record",
                         x = grid::unit(6.8, "mm"), y = grid::unit(0.5, "npc"),
                         just = c("left", "center"),
                         gp = grid::gpar(fontsize = 7.2, col = TOKEN_INK_PRIMARY, lineheight = 0.92,
                                         fontfamily = TOKEN_FONT_FAMILY))
        )
        c1 <- gtable::gtable_matrix("c1", matrix(list(gs[[1]], gs[[2]]), ncol = 1),
                                    widths = grid::unit(26, "mm"),
                                    heights = grid::unit(c(42, 22), "mm"))
        c2 <- gtable::gtable_matrix("c2", matrix(list(gs[[3]], gs[[4]], untested_key), ncol = 1),
                                    widths = grid::unit(28, "mm"),
                                    heights = grid::unit(c(20, 38, 12), "mm"))
        two_col <- gtable::gtable_matrix("g2col", matrix(list(c1, c2), nrow = 1),
                                         widths = grid::unit(c(27, 29), "mm"),
                                         heights = grid::unit(70, "mm"))
        two_col$vp <- grid::viewport(gp = grid::gpar(cex = 0.65))
        g$grobs[[gb_idx]] <- two_col
        gc_col <- g$layout$l[gb_idx]
        if (gc_col <= length(g$widths)) g$widths[gc_col] <- grid::unit(43, "mm")
      }
    }
    if (!is.null(g$grobs)) g$grobs <- lapply(g$grobs, reflow_guides_2col)
  } else if (inherits(g, "gTree") && !is.null(g$children)) {
    for (nm in names(g$children)) g$children[[nm]] <- reflow_guides_2col(g$children[[nm]])
  }
  g
}

for (li in seq_along(p_bub$layers)) {
  if (!is.null(p_bub$layers[[li]]$geom_params$grob)) {
    p_bub$layers[[li]]$geom_params$grob <- mark_untested_points(p_bub$layers[[li]]$geom_params$grob)
    p_bub$layers[[li]]$geom_params$grob <- reflow_guides_2col(p_bub$layers[[li]]$geom_params$grob)
  }
}
stopifnot(n_marked_untested == 56L)
cat(sprintf("[VERIFY fig02_N] Marked %d/140 untested directional cells as 'x' (84 tested: 10 p<0.05, 74 p>=0.05).\n", n_marked_untested))

p_N <- p_bub +
  ggplot2::labs(
    title = "CancerSEA Pathway Enrichment (irGSEA RRA)"
  ) +
  ggplot2::theme(
    plot.title      = ggplot2::element_text(size = 8.4, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.45, margin = ggplot2::margin(b = 1)),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin     = ggplot2::margin(10, 4, 4, 6)
  )

export_panel_ggplot(p_N, "fig02", "N", width_in = 4.90, height_in = 3.75, dpi = 300L)
rm(list = ls()); gc()
