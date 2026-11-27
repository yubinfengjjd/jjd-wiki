#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 1 Panel I (Atomic Panel Script)
# Native Package: irGSEA::irGSEA.upset (L1) on data_small/fig01/sfig01_irgsea_ln_neg.rds
# Physical Size : 7.20 x 4.40 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(ComplexHeatmap)
  library(grid)
})

lnn_obj <- readRDS(file.path(DATA_DIR, "fig01", "sfig01_irgsea_ln_neg.rds"))
stopifnot(is.list(lnn_obj), "RRA" %in% names(lnn_obj), nrow(lnn_obj$RRA) > 50)

# BLOCKER 1 FIX: irGSEA.upset() filters only pvalue < 0.05 and ignores direction;
# explicitly subset to direction == "up" so UpSet strictly reflects activated pathways!
lnn_obj$RRA <- lnn_obj$RRA[lnn_obj$RRA$direction == "up", , drop = FALSE]
n_up_sig <- sum(lnn_obj$RRA$pvalue < 0.05, na.rm = TRUE)
stopifnot(n_up_sig == 69L)
cat(sprintf("[VERIFY fig01_I] direction=='up' & pvalue<0.05 strictly == %d\n", n_up_sig))

ct_levels <- c("B cell", "Endo", "Fib", "Myeloid", "NK cell", "Plasma", "T cell", "Throcytes")

p_up <- irGSEA::irGSEA.upset(
  object         = lnn_obj,
  method         = "RRA",
  upset.width    = 14,
  upset.height   = 7,
  title.size     = 8.8,
  text.size      = 8.0,
  cluster.color  = unname(W2_PAL_FIG1_CT8[ct_levels]),
  bar.color      = "black",
  cluster.levels = ct_levels,
  mode           = "distinct",
  set.size       = 1
)

title_expr <- parse(text = paste0('bold("HallMark pathways activated in Tumor/LN"^"', intToUtf8(0x2212L), '"*" (RRA)")'))
p_I <- p_up +
  ggplot2::labs(title = title_expr) +
  ggplot2::theme(
    plot.title      = ggplot2::element_text(size = 9.4, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.54, margin = ggplot2::margin(b = 2)),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin     = ggplot2::margin(12, 6, 4, 14)
  )

export_panel_ggplot(p_I, "fig01", "I", width_in = 7.20, height_in = 4.40, dpi = 300L)
rm(list = ls()); gc()
