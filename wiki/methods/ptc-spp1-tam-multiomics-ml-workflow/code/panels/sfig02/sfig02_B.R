#!/usr/bin/env Rscript
# pmc13788201 — SFig. 2 Panel B (Average silhouette width, 4.00 x 3.625 in)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "sfig02", "sfig02_helpers.R"))

p_B <- s2_build_panel("silhouette", "Average silhouette width", "Silhouette width",
                      "#DF9046", "#F3D3B3", ylims = c(0, 1.04), y_breaks = seq(0, 1, 0.25))
export_panel_ggplot(p_B, "sfig02", "B", width_in = 4.00, height_in = 3.625, dpi = 300L)
rm(list = ls()); gc()
