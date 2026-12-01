# Atomic Panel Script: Fig 5J — CellChat Mural (C1_tPC_COL3A1, C2_SMC_FN1) -> C4_TipEC_PGF bubble plot
# Native pkg: CellChat S4 + ggplot2 (L2); Wiki ref: cellchat-dual-cohort-highlight-bubble

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(CellChat)
})

cc <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "cellchat_mural_ec.rds"))
df <- CellChat::subsetCommunication(
  cc, slot.name = "net",
  sources.use = c("C1_COL3A1+PC", "C2_FN1+SMC"),
  targets.use = "C4_tips_PGF+",
  thresh = 0.05
)

lr_order <- c(
  "PGF_VEGFR1", "COL1A1_ITGA1_ITGB1", "COL1A2_ITGA1_ITGB1",
  "COL4A1_ITGA1_ITGB1", "COL4A2_ITGA1_ITGB1", "COL6A1_ITGA1_ITGB1",
  "LAMA4_ITGA6_ITGB1", "COL1A1_ITGA9_ITGB1", "COL1A2_ITGA9_ITGB1",
  "COL4A1_ITGA9_ITGB1", "COL4A2_ITGA9_ITGB1", "JAG1_NOTCH1", "JAG1_NOTCH4"
)

df <- df %>%
  filter(interaction_name %in% lr_order) %>%
  mutate(src_pl = factor(to_paper_label(source), levels = c("C1_tPC_COL3A1", "C2_SMC_FN1")))

p <- build_cellchat_bubble(
  df = df,
  x_col = "src_pl", y_col = "interaction_name",
  x_levels = c("C1_tPC_COL3A1", "C2_SMC_FN1"),
  y_levels = lr_order,
  y_fs = 7.8, x_fs = 8.4, leg_fs = 6.9,
  size_range = c(1.6, 5.0),
  prob_breaks = c(0.05, 0.12, 0.20),
  leg_order = "prob_left",
  leg_box = c(0.01, 0.01, 0.56, 0.165)
)

save_panel_outputs(plot_obj = p, fig_id = "fig05", panel_id = "J", width_in = 3.16, height_in = 6.52)
cat("[DONE] fig05_J\n")
