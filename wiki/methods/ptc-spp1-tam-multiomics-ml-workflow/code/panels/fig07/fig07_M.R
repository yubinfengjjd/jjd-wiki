#!/usr/bin/env Rscript
# pmc13788201 — Fig. 7 Panel M (Atomic Panel Script: TCGA Testing Ridge CM + 7 Metrics, n=137)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))
suppressPackageStartupMessages({ library(ggplot2); library(cowplot); library(data.table) })

p_M <- w3b_build_ridge_cm("TCGA_test", is_meta_frozen = FALSE)
export_panel_ggplot(p_M, "fig07", "M", width_in = 3.30, height_in = 2.90, dpi = 300L)
rm(list = ls()); gc()
