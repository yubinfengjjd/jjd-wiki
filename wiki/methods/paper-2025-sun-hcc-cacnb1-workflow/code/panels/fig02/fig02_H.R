# src/panels/fig02/fig02_H.R — MBDS across fibrosis stages in GSE135251 & GSE162694
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "primitives.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig02_mbds_fibrosis.tsv"), check.names = FALSE)
st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig02_mbds_fibrosis_stats.tsv"), check.names = FALSE)
sub_df <- df[df$cohort == "GSE135251_GSE162694", , drop = FALSE]
p_val  <- st$p_value[st$cohort == "GSE135251_GSE162694"][1]

p <- prim_violin_box_cohort(
  df = sub_df, group_col = "fibrosis_group", val_col = "mbds_z",
  group_levels = c("F0-1", "F2", "F3-4"),
  box_pal = PAL_FIBROSIS, violin_pal = PAL_FIBROSIS_V,
  star_label = p_to_star(p_val, "ns"),
  cohort_label = "GSE135251 & GSE162694", top_title = NULL,
  y_lab = "MBDS (z-score)", notched = FALSE, show_y_title = FALSE
)
save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig02", "fig02_H.pdf"), 2.04, 2.35)
