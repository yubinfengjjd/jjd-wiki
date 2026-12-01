# Atomic Panel Script: Fig 6F — CellChat C4_TipEC_PGF -> Macrophage/Monocyte bubble plot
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
df <- CellChat::subsetCommunication(
  cc, slot.name = "net",
  sources.use = "C4_tips_PGF+",
  targets.use = c("Macrophage", "Monocyte"),
  thresh = 0.05
)

lr_want <- c("TGFB1_TGFBR1_TGFBR2", "CCL14_CCR1", "CXCL12_CXCR4", "MIF_CD74_CXCR4", "MIF_CD74_CD44")
df <- df %>%
  mutate(iname_chr = as.character(interaction_name)) %>%
  filter(iname_chr %in% lr_want) %>%
  mutate(
    lr_disp = ifelse(iname_chr == "TGFB1_TGFBR1_TGFBR2", "TGFB1_TGFBR1/2", iname_chr),
    pair_label = paste0("C4_TipEC_PGF->", as.character(target))
  )

lr_disp_ord <- c("TGFB1_TGFBR1/2", "CCL14_CCR1", "CXCL12_CXCR4", "MIF_CD74_CXCR4", "MIF_CD74_CD44")

# Original Fig 6F places vertical Communication Probability colorbar on LEFT and vertical prob size on RIGHT in bottom-left!
p <- build_cellchat_bubble(
  df = df,
  x_col = "lr_disp", y_col = "pair_label",
  x_levels = lr_disp_ord,
  y_levels = c("C4_TipEC_PGF->Monocyte", "C4_TipEC_PGF->Macrophage"),
  y_fs = 8.4, x_fs = 8.2, leg_fs = 7.2,
  size_range = c(2.0, 5.6),
  leg_order = "cbar_left",
  leg_box = c(0.01, 0.02, 0.45, 0.40)
)

save_panel_outputs(plot_obj = p, fig_id = "fig06", panel_id = "F", width_in = 4.32, height_in = 3.36)
cat("[DONE] fig06_F\n")
