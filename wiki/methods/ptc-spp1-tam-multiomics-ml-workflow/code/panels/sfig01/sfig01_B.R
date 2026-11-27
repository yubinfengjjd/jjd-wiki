#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — SFig. 1 Panel B (Atomic Panel Script)
# Native Package: irGSEA::irGSEA.upset (ANT Hallmark RRA Upset)
# Physical Size : 7.60 x 3.60 in (exact 1:1 vector PDF + 300-DPI PNG)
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
  library(ComplexHeatmap)
  library(grid)
})

ant_obj <- readRDS(file.path(DATA_DIR, "fig01", "sfig01_irgsea_ant.rds"))
stopifnot(is.list(ant_obj), "RRA" %in% names(ant_obj), nrow(ant_obj$RRA) > 50)

# Strictly subset to direction == "up" so UpSet reflects activated pathways only (68 up; excludes 43 down)
ant_obj$RRA <- ant_obj$RRA[ant_obj$RRA$direction == "up", , drop = FALSE]
n_up_sig <- sum(ant_obj$RRA$pvalue < 0.05, na.rm = TRUE)
stopifnot(n_up_sig == 68L)
cat(sprintf("[VERIFY sfig01_B] direction=='up' & pvalue<0.05 strictly == %d\n", n_up_sig))

ct_levels <- c("B cell", "Endo", "Fib", "Myeloid", "NK cell", "Plasma", "T cell", "Throcytes")

p_up <- irGSEA::irGSEA.upset(
  object = ant_obj,
  method = "RRA",
  upset.width = 14,
  upset.height = 7,
  title.size = 8.5,
  text.size = 7.8,
  cluster.color = unname(TOKEN_PAL_FIG1_CT8[ct_levels]),
  bar.color = "black",
  cluster.levels = ct_levels,
  mode = "distinct",
  set.size = 1
)

p <- p_up +
  ggplot2::labs(title = "HallMark pathways activated in ANT (RRA)") +
  ggplot2::theme(
    plot.title      = ggplot2::element_text(size = 9.4, face = "bold", colour = TOKEN_INK_PRIMARY, hjust = 0.52, margin = ggplot2::margin(b = 2)),
    plot.background = ggplot2::element_rect(fill = "white", colour = NA),
    plot.margin     = ggplot2::margin(10, 6, 4, 14)
  )

export_panel_ggplot(p, "sfig01", "B", width_in = 7.60, height_in = 3.60, dpi = 300L)
rm(list = ls()); gc()
