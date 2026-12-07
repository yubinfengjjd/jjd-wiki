# src/panels/fig09/fig09_B.R — GSE14520 (training cohort) Track A locked-cutpoint GBM survival card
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

sc <- sc_all[sc_all$track == "primary_leakage_free" & sc_all$cohort == "GSE14520", , drop = FALSE]
dg <- dg_all[dg_all$track == "primary_leakage_free" & dg_all$cohort == "GSE14520", , drop = FALSE]

draw_fn <- prim_fig09_survival_card(sc, dg, sf_all$primary$GSE14520$sf_locked, "GSE14520 (training cohort)")
save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig09", "fig09_B.pdf"), 5.64, 2.66, draw_fn = draw_fn)
