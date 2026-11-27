#!/usr/bin/env Rscript
# pmc13788201 — Fig. 7 Panel P (Atomic Panel Script: Meta-PTC Frozen Ridge CM + 7 Metrics + Scale-Shift Note, n=33)
.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) dirname(dirname(dirname(normalizePath(.this_script)))) else "src"
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))
suppressPackageStartupMessages({ library(ggplot2); library(cowplot); library(data.table) })

p_P <- w3b_build_ridge_cm("MetaPTC_frozen", is_meta_frozen = TRUE)
export_panel_ggplot(p_P, "fig07", "P", width_in = 3.30, height_in = 3.10, dpi = 300L)
rm(list = ls()); gc()
