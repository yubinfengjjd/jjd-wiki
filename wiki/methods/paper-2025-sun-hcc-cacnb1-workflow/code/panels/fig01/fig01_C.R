# src/panels/fig01/fig01_C.R — ConsensusClusterPlus k=2 matrix (native RDS -> ComplexHeatmap)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(PAPER_ROOT, "src", "primitives.R"))

obj <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig01_consensus_k2.rds"))
draw_fn <- prim_consensus_heatmap(
  mat = obj$consensusMatrix_k2,
  hclust_obj = obj$consensusTree_k2,
  cluster_vec = obj$clusters$cluster,
  width_mm = 48.0,
  height_mm = 48.0,
  bottom_title = "Consensus matrix k=2",
  show_colorbar = FALSE
)

save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig01", "fig01_C.pdf"), 2.10, 2.85, draw_fn = draw_fn)
