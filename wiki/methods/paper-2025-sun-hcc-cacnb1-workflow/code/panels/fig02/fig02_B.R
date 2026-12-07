# src/panels/fig02/fig02_B.R — MBDS in Combined_NASH (MBC1 vs MBC2)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "primitives.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig02_mbds_cohorts.tsv"), check.names = FALSE)
st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig02_mbds_cohorts_stats.tsv"), check.names = FALSE)
sub_df <- df[df$cohort == "Combined_NASH", , drop = FALSE]
p_val  <- st$p_value[st$cohort == "Combined_NASH"][1]

p <- prim_violin_box_cohort(
  df = sub_df, group_col = "group", val_col = "mbds_z",
  group_levels = c("MBC1", "MBC2"),
  box_pal = PAL_MBC, violin_pal = PAL_MBC_VIOLIN,
  star_label = p_to_star(p_val, "ns"),
  cohort_label = NULL, top_title = "Combined_NASH",
  y_lab = "MBDS (z-score)", notched = TRUE, show_y_title = TRUE,
  closed_box = TRUE
)
save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig02", "fig02_B.pdf"), 1.98, 2.35)
