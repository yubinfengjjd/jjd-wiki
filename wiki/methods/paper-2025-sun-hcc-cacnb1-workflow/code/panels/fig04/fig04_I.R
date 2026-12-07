# src/panels/fig04/fig04_I.R — Native CellChat::netVisual_bubble Epithelial high-GM sender L-R plot (locked width with 4H)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))
source(file.path(p_root, "src", "primitives_wave2.R"))

cc <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "fig04_cellchat_gm.rds"))
lr <- read.delim(file.path(PAPER_ROOT, "data_small", "fig04_cellchat_epithelia_lr.tsv"), check.names = FALSE)
top_lr <- lr %>%
  group_by(interaction_name_2) %>%
  summarise(max_p = max(prob, na.rm = TRUE), n_edges = n(), .groups = "drop") %>%
  arrange(desc(n_edges), desc(max_p)) %>%
  slice_head(n = 42) %>%
  pull(interaction_name_2) %>%
  sort()

lp_all <- log10(lr$prob[lr$interaction_name_2 %in% top_lr & lr$prob > 0])
draw_fn <- prim_cellchat_epithelia_dotplot(
  cc_obj = cc, source_name = "high_Epithelia", lr_levels = top_lr,
  box_label = "Source:\nEpithelial cells\nwith high GM", box_colour = "#E3342F",
  lp_min = min(lp_all, na.rm = TRUE), lp_max = max(lp_all, na.rm = TRUE),
  lock_panel_w_pt = 555.0, lock_panel_h_pt = 102.0
)
save_panel_pdf_png(NULL, file.path(PAPER_ROOT, "runs", "panels", "fig04", "fig04_I.pdf"), 10.34, 2.90, draw_fn = draw_fn)
