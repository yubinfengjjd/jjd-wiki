#!/usr/bin/env Rscript
# pmc13788201 — SFig. 2 Panel E (Number of constituent NMF programs, 4.00 x 3.625 in)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "sfig02", "sfig02_helpers.R"))

d <- s2_load_data()
p_E <- s2_build_panel("n_constituent_programs", "Number of constituent NMF programs", "Number of programs",
                      "#69A68B", "#C4DFD2", ylims = c(0, max(d$n_constituent_programs) * 1.08),
                      y_breaks = seq(0, 50, 10))
export_panel_ggplot(p_E, "sfig02", "E", width_in = 4.00, height_in = 3.625, dpi = 300L)
rm(list = ls()); gc()
