# src/panels/fig01/fig01_J.R — Notch signaling raincloud (half-violin + box + jitter)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(PAPER_ROOT, "src", "primitives.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_fibrosis_features.tsv"), check.names = FALSE)
st <- read.delim(file.path(PAPER_ROOT, "data_small", "fig01_fibrosis_features_stats.tsv"), check.names = FALSE)
star_lbl <- p_to_star(st$wilcox_p[st$feature == "Notch_signaling"][1], "#")

draw_fn <- prim_raincloud_split(
  df, cluster_col = "cluster", val_col = "Notch_signaling",
  star_label = star_lbl, x_lab = "Notch signaling",
  y_lab = "ssGSEA z-score", show_y_title = TRUE, show_legend = FALSE,
  lock_panel_w_pt = 92.0, lock_panel_h_pt = 138.0
)
save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_J.pdf"), 1.78, 2.45, draw_fn = draw_fn)
