# src/panels/fig03/fig03_F.R — Validation ROC+95% CI in GSE130970 (External Validation)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "primitives.R"))

roc_all <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_validation_roc_curves.tsv"), check.names = FALSE)
emp_all <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_validation_empirical_roc.tsv"), check.names = FALSE)
auc_all <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_validation_auc_summary.tsv"), check.names = FALSE)
sub_roc <- roc_all[roc_all$cohort == "GSE130970", , drop = FALSE]
sub_emp <- emp_all[emp_all$cohort == "GSE130970", , drop = FALSE]
sub_auc <- auc_all[auc_all$cohort == "GSE130970", , drop = FALSE]

p <- prim_roc_ci_panel(
  sub_roc, sub_emp, sub_auc$auc[1], sub_auc$ci_low[1], sub_auc$ci_high[1],
  title_txt = "GSE130970 (External Validation)", show_y_title = TRUE
)
save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig03", "fig03_F.pdf"), 3.40, 3.65)
