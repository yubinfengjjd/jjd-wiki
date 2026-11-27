#!/usr/bin/env Rscript
# pmc13788201 — Fig. 7 Panel L (Atomic Panel Script: TCGA Testing Ridge ROC + 95% CI, n=137)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))
suppressPackageStartupMessages({ library(pROC); library(ggplot2); library(data.table) })

p_L <- w3b_build_ridge_roc("TCGA_test", "TCGA (Testing)", seed = 43L)
export_panel_ggplot(p_L, "fig07", "L", width_in = 3.00, height_in = 2.90, dpi = 300L)
rm(list = ls()); gc()
