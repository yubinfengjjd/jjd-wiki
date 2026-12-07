# src/panels/fig03/fig03_I.R — Comparator AUC horizontal bars in GSE130970 (External Validation)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "primitives.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_comparator_auc_forest.tsv"), check.names = FALSE)
sub_df <- df[df$cohort == "GSE130970", , drop = FALSE]
p <- prim_comparator_bar_ci(sub_df, title_txt = "GSE130970 (External Validation)")
save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig03", "fig03_I.pdf"), 3.40, 3.25)
