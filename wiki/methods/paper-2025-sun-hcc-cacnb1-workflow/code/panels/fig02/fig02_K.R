# src/panels/fig02/fig02_K.R — MBDS vs ECM assembly density scatter (n=744 dedup primary)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "primitives.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig02_mbds_ecm_scatter.tsv"), check.names = FALSE)
st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig02_mbds_ecm_stats.tsv"), check.names = FALSE)

p <- prim_density_scatter(
  df = df, x_col = "mbds_z", y_col = "ecm_assembly_z",
  r_val = st$pearson_r[1], p_val = st$p_value[1], n_val = st$n_dedup[1],
  x_lab = "MBDS", y_lab = "ECM assembly",
  pt_size = CORR_PT_SIZE, pt_alpha = CORR_PT_ALPHA
)
save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig02", "fig02_K.pdf"), 1.98, 2.35)
