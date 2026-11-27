#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 1 Panel C (Atomic Panel Script)
# Native Package: irGSEA::irGSEA.bubble (Tumor LN- Bidirectional Hallmark RRA)
# Physical Size : 6.00 x 6.60 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.tokens_path <- if (!is.na(.this_script) && nzchar(.this_script)) {
  file.path(dirname(dirname(dirname(normalizePath(.this_script)))), "figures", "theme_tokens.R")
} else {
  file.path("src", "figures", "theme_tokens.R")
}
source(.tokens_path)

suppressPackageStartupMessages({
  library(irGSEA)
  library(ggplot2)
  library(gtable)
  library(grid)
})

lnn_obj <- readRDS(file.path(DATA_DIR, "fig01", "sfig01_irgsea_ln_neg.rds"))
stopifnot(is.list(lnn_obj), "RRA" %in% names(lnn_obj), nrow(lnn_obj$RRA) > 50)

ct_levels <- c("B cell", "Endo", "Fib", "Myeloid", "NK cell", "Plasma", "T cell", "Throcytes")
pal_ct8 <- c(
  "B cell"    = "#4D53F5",
  "Endo"      = "#CD2B27",
  "Fib"       = "#619344",
  "Myeloid"   = "#F0DC6C",
  "NK cell"   = "#3F607D",
  "Plasma"    = "#AF5926",
  "T cell"    = "#52AEE0",
  "Throcytes" = "#781A61"
)

p_bub <- irGSEA::irGSEA.bubble(
  object = lnn_obj,
  method = "RRA",
  top = 50,
  cluster.color = unname(pal_ct8[ct_levels]),
  direction.color = c("#3B6BA5", "#DE2D26"),
  significance.color = c("#A8DEE0", "#F8766D"),
  cluster_rows = TRUE,
  cluster.levels = ct_levels
)

# Recursively remove duplicate right legend box on SFig 1C (shared legend is shown on SFig 1D)
# irGSEA::irGSEA.bubble returns a ggplotify wrapper whose layer 2 (GeomCustomAnn) holds the gtable.
strip_guides <- function(g) {
  if (inherits(g, "gtable")) {
    gb_idx <- grep("guide-box", g$layout$name)
    if (length(gb_idx) > 0) {
      gb_cols <- unique(unlist(mapply(seq, g$layout$l[gb_idx], g$layout$r[gb_idx], SIMPLIFY = FALSE)))
      g <- gtable::gtable_filter(g, "guide-box", invert = TRUE)
      for (cc in gb_cols) {
        if (cc <= length(g$widths)) g$widths[cc] <- grid::unit(0, "pt")
      }
    }
    if (!is.null(g$grobs)) g$grobs <- lapply(g$grobs, strip_guides)
  } else if (inherits(g, "gTree") && !is.null(g$children)) {
    for (nm in names(g$children)) g$children[[nm]] <- strip_guides(g$children[[nm]])
  }
  g
}
for (li in seq_along(p_bub$layers)) {
  if (!is.null(p_bub$layers[[li]]$geom_params$grob)) {
    p_bub$layers[[li]]$geom_params$grob <- strip_guides(p_bub$layers[[li]]$geom_params$grob)
  }
}

n_nom   <- sum(lnn_obj$RRA$pvalue < 0.05, na.rm = TRUE)
n_fdr   <- sum(lnn_obj$RRA$padj_BH < 0.05, na.rm = TRUE)
n_tests <- nrow(lnn_obj$RRA)

p <- p_bub +
  ggplot2::labs(
    title = paste0("Tumor (LN", intToUtf8(0x2212L), ") Hallmark pathways (irGSEA RRA)")
  ) +
  ggplot2::theme(
    plot.title      = ggplot2::element_text(size = 8.8, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.62, margin = ggplot2::margin(b = 2)),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin     = ggplot2::margin(12, 4, 4, 4)
  )

export_panel_ggplot(p, "sfig01", "C", width_in = 6.00, height_in = 6.60, dpi = 300L)
rm(list = ls()); gc()
