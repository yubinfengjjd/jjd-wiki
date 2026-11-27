#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 1 Panel D (Atomic Panel Script)
# Native Package: irGSEA::irGSEA.bubble (Tumor LN+ Bidirectional Hallmark RRA)
# Physical Size : 7.20 x 6.60 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(grid)
})

lnp_obj <- readRDS(file.path(DATA_DIR, "fig01", "sfig01_irgsea_ln_pos.rds"))
stopifnot(is.list(lnp_obj), "RRA" %in% names(lnp_obj), nrow(lnp_obj$RRA) > 50)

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
  object = lnp_obj,
  method = "RRA",
  top = 50,
  cluster.color = unname(pal_ct8[ct_levels]),
  direction.color = c("#3B6BA5", "#DE2D26"),
  significance.color = c("#A8DEE0", "#F8766D"),
  cluster_rows = TRUE,
  cluster.levels = ct_levels
)

n_nom   <- sum(lnp_obj$RRA$pvalue < 0.05, na.rm = TRUE)
n_fdr   <- sum(lnp_obj$RRA$padj_BH < 0.05, na.rm = TRUE)
n_tests <- nrow(lnp_obj$RRA)

p <- p_bub +
  ggplot2::labs(
    title = "Tumor (LN+) Hallmark pathways (irGSEA RRA)"
  ) +
  ggplot2::theme(
    plot.title      = ggplot2::element_text(size = 8.8, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.45, margin = ggplot2::margin(b = 2)),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin     = ggplot2::margin(12, 4, 4, 4)
  )

export_panel_ggplot(p, "sfig01", "D", width_in = 7.20, height_in = 6.60, dpi = 300L)
rm(list = ls()); gc()
