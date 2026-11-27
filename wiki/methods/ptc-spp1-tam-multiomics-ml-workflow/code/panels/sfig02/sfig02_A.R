#!/usr/bin/env Rscript
# pmc13788201 — SFig. 2 Panel A (Sample coverage, 4.00 x 3.625 in)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "sfig02", "sfig02_helpers.R"))

p_A <- s2_build_panel("sample_coverage", "Sample coverage", "Sample coverage",
                      "#68737E", "#D6DBE0", ylims = c(0, 1.04), y_breaks = seq(0, 1, 0.25))
export_panel_ggplot(p_A, "sfig02", "A", width_in = 4.00, height_in = 3.625, dpi = 300L)
rm(list = ls()); gc()
