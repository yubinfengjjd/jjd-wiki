# Atomic Panel Script: Fig 6C — CellChat C8_iFib_CCL19 -> TME bubble plot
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

cc <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "cellchat_tme_all.rds"))
df <- CellChat::subsetCommunication(cc, slot.name = "net", sources.use = "C8_Fib_CCL19", thresh = 0.05)

lr_order <- c("CCL19_CCR7", "CXCL9_CXCR3", "CXCL10_CXCR3", "CXCL11_CXCR3",
              "CXCL12_CXCR4", "MIF_CD74_CXCR4", "MIF_CD74_CD44", "CSF1_CSF1R")
tme_targets <- c("T cells CD8+", "T cells CD4+", "Cycling T-cells", "NK cells", "NKT cells",
                 "B cells Memory", "B cells Naive", "Plasmablasts", "Macrophage", "Monocyte",
                 "Cycling Myeloid", "DCs", "Epi")

df <- df %>%
  filter(interaction_name %in% lr_order, target %in% tme_targets) %>%
  mutate(pair_label = paste0("C8_iFib_CCL19->", gsub(" ", "_", target)))

y_levels <- rev(unique(df$pair_label))

p <- build_cellchat_bubble(
  df = df,
  x_col = "interaction_name", y_col = "pair_label",
  x_levels = lr_order, y_levels = y_levels,
  y_fs = 8.0, x_fs = 8.0, leg_fs = 7.2,
  size_range = c(1.8, 5.2),
  leg_order = "prob_left",
  leg_box = c(0.01, 0.01, 0.46, 0.175)
)

save_panel_outputs(plot_obj = p, fig_id = "fig06", panel_id = "C", width_in = 4.32, height_in = 6.60)
cat("[DONE] fig06_C\n")
