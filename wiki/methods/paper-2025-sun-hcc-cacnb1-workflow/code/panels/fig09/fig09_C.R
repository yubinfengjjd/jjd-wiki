# src/panels/fig09/fig09_C.R — TCGA-LIHC (testing 1) Track A locked-cutpoint GBM survival card
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave4.R"))
source(file.path(p_root, "src", "primitives_wave4.R"))

sf_all <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig09_survfit_list.rds"))
sc_all <- read.delim(file.path(PAPER_ROOT, "data_small", "fig09_survival_risk_scores.tsv"), check.names = FALSE)
dg_all <- read.delim(file.path(PAPER_ROOT, "data_small", "fig09_cox_ph_epv_diagnostics.tsv"), check.names = FALSE)

sc <- sc_all[sc_all$track == "primary_leakage_free" & sc_all$cohort == "TCGA-LIHC", , drop = FALSE]
dg <- dg_all[dg_all$track == "primary_leakage_free" & dg_all$cohort == "TCGA-LIHC", , drop = FALSE]

draw_fn <- prim_fig09_survival_card(sc, dg, sf_all$primary$TCGA_LIHC$sf_locked, "TCGA-LIHC (testing 1)")
save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig09", "fig09_C.pdf"), 5.64, 2.66, draw_fn = draw_fn)
