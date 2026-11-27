#!/usr/bin/env Rscript
# pmc13788201 — Fig. 7 Panel H (Atomic Panel Script: TCGA Training Ridge Boxplot, n=318)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))
suppressPackageStartupMessages({ library(ggplot2); library(data.table) })

p_H <- w3b_build_ridge_boxplot("TCGA_train", "TCGA (Training)", seed = 42L)
export_panel_ggplot(p_H, "fig07", "H", width_in = 2.55, height_in = 2.90, dpi = 300L)
rm(list = ls()); gc()
