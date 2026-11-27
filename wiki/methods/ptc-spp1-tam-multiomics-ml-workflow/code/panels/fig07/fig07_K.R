#!/usr/bin/env Rscript
# pmc13788201 — Fig. 7 Panel K (Atomic Panel Script: TCGA Testing Ridge Boxplot, n=137)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))
suppressPackageStartupMessages({ library(ggplot2); library(data.table) })

p_K <- w3b_build_ridge_boxplot("TCGA_test", "TCGA (Testing)", seed = 43L)
export_panel_ggplot(p_K, "fig07", "K", width_in = 2.55, height_in = 2.90, dpi = 300L)
rm(list = ls()); gc()
