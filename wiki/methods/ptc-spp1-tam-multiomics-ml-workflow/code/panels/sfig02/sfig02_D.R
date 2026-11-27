#!/usr/bin/env Rscript
# pmc13788201 — SFig. 2 Panel D (Number of consensus genes, 4.00 x 3.625 in)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "sfig02", "sfig02_helpers.R"))

d <- s2_load_data()
p_D <- s2_build_panel("n_consensus_genes", "Number of consensus genes", "Number of genes",
                      "#C26F6D", "#EACECE", ylims = c(0, max(d$n_consensus_genes) * 1.08),
                      y_breaks = seq(0, 100, 25))
export_panel_ggplot(p_D, "sfig02", "D", width_in = 4.00, height_in = 3.625, dpi = 300L)
rm(list = ls()); gc()
