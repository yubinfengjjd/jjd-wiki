# src/panels/fig02/fig02_C.R — MBDS across Control/NAFL/NASH in GSE59045 (n=15)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "primitives.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig02_mbds_cohorts.tsv"), check.names = FALSE)
st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig02_mbds_cohorts_stats.tsv"), check.names = FALSE)
sub_df <- df[df$cohort == "GSE59045", , drop = FALSE]
p_val  <- st$p_value[st$cohort == "GSE59045"][1]

p <- prim_violin_box_cohort(
  df = sub_df, group_col = "group", val_col = "mbds_z",
  group_levels = c("Control", "NAFL", "NASH"),
  box_pal = PAL_DISEASE, violin_pal = PAL_DISEASE_V,
  star_label = p_to_star(p_val, "ns"),
  cohort_label = "GSE59045", top_title = NULL,
  y_lab = "MBDS (z-score)", notched = FALSE, show_y_title = FALSE
)
save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig02", "fig02_C.pdf"), 2.04, 2.35)
