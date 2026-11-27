#!/usr/bin/env Rscript
# pmc13788201 — SFig. 2 Panel C (Within-metaprogram similarity, 4.00 x 3.625 in)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "sfig02", "sfig02_helpers.R"))

p_C <- s2_build_panel("within_similarity", "Within-metaprogram similarity", "Mean cosine similarity",
                      "#2DB1DC", "#C3E9F4", ylims = c(0, 1.04), y_breaks = seq(0, 1, 0.25))
export_panel_ggplot(p_C, "sfig02", "C", width_in = 4.00, height_in = 3.625, dpi = 300L)
rm(list = ls()); gc()
