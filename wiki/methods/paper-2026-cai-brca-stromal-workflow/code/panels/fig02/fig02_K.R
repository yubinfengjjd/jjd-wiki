# Atomic Panel Script: Fig 2K — CellChat Fib -> Malignant COLLAGEN signaling bubble plot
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

cc <- readRDS(file.path(PAPER_ROOT, "data_small", "objects", "cellchat_fib_malig.rds"))
df <- CellChat::subsetCommunication(cc, slot.name = "net", targets.use = "Malignant", thresh = 0.05)

lr_order <- c("COL1A1_CD44","COL1A2_CD44","COL6A1_CD44","COL6A2_CD44","COL6A3_CD44",
              "COL1A1_SDC4","COL1A2_SDC4","COL6A1_SDC4","COL6A2_SDC4","COL6A3_SDC4")

df <- df %>%
  filter(interaction_name %in% lr_order, source != "Malignant") %>%
  mutate(
    src_pl = to_paper_label(source),
    pair_label = paste0(src_pl, "->Malignant")
  )

y_ord_pref <- c(
  "C1_mFib_ACTA2->Malignant", "C14_tFib_A2M->Malignant", "C11_tFib_ENO1->Malignant",
  "C12_apFib_CD74->Malignant", "C10_lpFib_ABCA8->Malignant", "C13_lpFib_LUM->Malignant",
  "C2_ifnFib_HSPA6->Malignant", "C3_lpFib_PLA2G2A->Malignant", "C4_iFib_BNC2->Malignant",
  "C6_iFib_NFKB1->Malignant", "C7_lpFib_APOD->Malignant", "C8_iFib_CCL19->Malignant",
  "C9_mFib_COL12A1->Malignant"
)
y_present <- intersect(y_ord_pref, unique(df$pair_label))
y_extra <- setdiff(unique(df$pair_label), y_present)
y_levels <- c(y_present, y_extra)

highlight_rows <- c(
  "C1_mFib_ACTA2->Malignant", "C11_tFib_ENO1->Malignant", "C10_lpFib_ABCA8->Malignant",
  "C13_lpFib_LUM->Malignant", "C3_lpFib_PLA2G2A->Malignant", "C8_iFib_CCL19->Malignant",
  "C9_mFib_COL12A1->Malignant"
)

p <- build_cellchat_bubble(
  df = df,
  x_col = "interaction_name", y_col = "pair_label",
  x_levels = lr_order, y_levels = y_levels,
  highlight_y = highlight_rows,
  y_fs = 8.4, x_fs = 8.2, leg_fs = 7.4,
  size_range = c(1.8, 5.2),
  prob_breaks = c(0.06, 0.10, 0.14),
  leg_order = "prob_left",
  leg_box = c(0.01, 0.008, 0.35, 0.165),
  bottom_pad_pt = 22
)

save_panel_outputs(plot_obj = p, fig_id = "fig02", panel_id = "K", width_in = 5.22, height_in = 5.66)
cat("[DONE] fig02_K\n")
