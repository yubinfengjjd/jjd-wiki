# Atomic Panel Script: SFig 6D — Native CellChat full-DB C4_TipEC_PGF -> TME bubble plot [Errata-corrected + Plotmath Superscript]
# Native pkg: CellChat + ggplot2 (L2)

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
tme_targets <- setdiff(levels(cc@idents), c(FIB_RAW_ORDER, EC_RAW_ORDER, MURAL_RAW_ORDER))

df <- subsetCommunication(cc, sources.use = "C4_tips_PGF+", targets.use = tme_targets, thresh = 0.05)
df$interaction_chr <- as.character(df$interaction_name)

df$lr_disp <- ifelse(df$interaction_chr == "TGFB1_TGFBR1_TGFBR2", "TGFB1_TGFBR1/2", df$interaction_chr)
canon_lrs <- c(
  "TGFB1_TGFBR1/2", "CCL14_CCR1", "CXCL12_CXCR4",
  "MIF_CD74_CXCR4", "MIF_CD74_CD44", "MIF_CD74_CXCR2",
  "LGALS9_CD45", "LGALS9_HAVCR2", "LGALS9_CD44", "LGALS9_P4HB",
  "LAMA4_CD44", "LAMA5_CD44", "LAMB1_CD44", "LAMB2_CD44", "LAMC1_CD44"
)
present_lrs <- canon_lrs[canon_lrs %in% df$lr_disp]
if (length(present_lrs) < 10) {
  extra <- df %>% group_by(lr_disp) %>% summarise(mp = mean(prob), .groups = "drop") %>%
    arrange(desc(mp)) %>% pull(lr_disp)
  present_lrs <- unique(c(present_lrs, head(setdiff(extra, present_lrs), 15 - length(present_lrs))))
}

sub <- df %>%
  filter(lr_disp %in% present_lrs) %>%
  mutate(
    target_raw = as.character(target),
    pair_label = paste0("C4_TipEC_PGF->", target_raw)
  ) %>%
  group_by(pair_label, lr_disp) %>%
  summarise(prob = max(prob, na.rm = TRUE), .groups = "drop")

y_ord <- sort(unique(sub$pair_label))

# Vector plotmath labeler: converts trailing '+' (e.g. CD8+, CD4+) into true vector superscript without Windows tofu boxes
to_plotmath_y <- function(lbs) {
  exprs <- lapply(lbs, function(s) {
    if (grepl("\\+$", s)) {
      base <- sub("\\+$", "", s)
      bquote(.(base)^"+")
    } else {
      s
    }
  })
  as.expression(exprs)
}

p <- build_cellchat_bubble(
  df = sub,
  x_col = "lr_disp",
  y_col = "pair_label",
  x_levels = present_lrs,
  y_levels = y_ord,
  y_labels = to_plotmath_y(y_ord),
  y_fs = 7.8, x_fs = 7.4, leg_fs = 7.2,
  size_range = c(1.5, 4.8),
  leg_order = "prob_left",
  leg_box = c(0.01, 0.01, 0.37, 0.19)
)

save_panel_outputs(plot_obj = p, fig_id = "sfig06", panel_id = "D", width_in = 5.46, height_in = 6.42)
cat(sprintf("[DONE] sfig06_D (C4_TipEC_PGF -> %d TME targets x %d LR pairs, vector superscripts)\n", length(y_ord), length(present_lrs)))
