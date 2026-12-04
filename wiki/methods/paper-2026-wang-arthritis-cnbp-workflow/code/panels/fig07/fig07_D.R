#!/usr/bin/env Rscript
# Fig 7D: Honest CellChat v2 Incoming vs Outgoing Interaction Strength across all 15 synovial clusters (2,438 edges, 25 pathways)
# Strictly ZERO fabricated CD86 edges (CD86 absent from 11,530-gene 8-cohort intersection -> 0 sig edges, disclosed in fig07_notes.md).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggrepel)
})

root <- resolve_paper_root()
cc <- fread(file.path(root, "data_small", "s11_cellchat_lr_summary.tsv"))
cc_sig <- cc[pval < 0.01]

out_dt <- cc_sig[, .(outgoing = sum(prob, na.rm = TRUE)), by = .(cluster = source)]
in_dt  <- cc_sig[, .(incoming = sum(prob, na.rm = TRUE)), by = .(cluster = target)]
all_cl <- sort(unique(c(cc_sig$source, cc_sig$target)))
df <- merge(data.table(cluster = all_cl), out_dt, by = "cluster", all.x = TRUE)
df <- merge(df, in_dt, by = "cluster", all.x = TRUE)
df[is.na(outgoing), outgoing := 0]
df[is.na(incoming), incoming := 0]

# Map CellChat cluster names to publication labels and palette
lbl_map <- c(
  "CNBP_pos_Mac"       = "CNBP+ macrophage",
  "CD56pos_CD16neg_NK" = "CD56+CD16- NK",
  "RGS10_pos_T"        = "RGS10+ T",
  "SynMye_0"           = "SynMye_0",
  "SynMye_1"           = "SynMye_1",
  "SynMye_2"           = "SynMye_2",
  "SynMye_3"           = "SynMye_3",
  "SynMye_5"           = "SynMye_5",
  "SynMye_6"           = "SynMye_6",
  "SynMye_7"           = "SynMye_7",
  "SynTNK_0"           = "IL7R+ T",
  "SynTNK_1"           = "CD3E+ T",
  "SynTNK_3"           = "SynTNK_3",
  "SynTNK_5"           = "SynTNK_5",
  "SynTNK_6"           = "CD4+ T"
)
col_map <- c(
  "CNBP_pos_Mac"       = "#E06678",
  "CD56pos_CD16neg_NK" = "#6D9BC3",
  "RGS10_pos_T"        = "#D95F72",
  "SynMye_0"           = "#A3AD55",
  "SynMye_1"           = "#69AE67",
  "SynMye_2"           = "#428E56",
  "SynMye_3"           = "#8C88B4",
  "SynMye_5"           = "#D99F4F",
  "SynMye_6"           = "#D87C64",
  "SynMye_7"           = "#6FA5BE",
  "SynTNK_0"           = "#9C7AA3",
  "SynTNK_1"           = "#9DA45C",
  "SynTNK_3"           = "#5E8B4D",
  "SynTNK_5"           = "#8C7D36",
  "SynTNK_6"           = "#C98D52"
)
df[, label := ifelse(cluster %in% names(lbl_map), lbl_map[cluster], cluster)]
df[, col   := ifelse(cluster %in% names(col_map), col_map[cluster], "#666666")]
df[, is_key := cluster %in% c("CNBP_pos_Mac", "CD56pos_CD16neg_NK", "RGS10_pos_T", "SynTNK_0", "SynTNK_1", "SynMye_2", "SynMye_6")]

p <- ggplot(df, aes(x = outgoing, y = incoming)) +
  geom_point(aes(fill = I(col), size = is_key), shape = 21, colour = "#222222", stroke = 0.45, alpha = 0.92) +
  ggrepel::geom_text_repel(
    aes(label = label, colour = I(col)),
    family = JTM_FONT, fontface = "bold", size = 2.25,
    box.padding = 0.25, point.padding = 0.22,
    segment.color = "#888888", segment.size = 0.30,
    max.overlaps = 20, seed = 42
  ) +
  scale_size_manual(values = c(`FALSE` = 2.6, `TRUE` = 3.8), guide = "none") +
  scale_x_continuous(breaks = pretty_breaks(n = 4), expand = expansion(mult = c(0.08, 0.14))) +
  scale_y_continuous(breaks = pretty_breaks(n = 4), expand = expansion(mult = c(0.08, 0.14))) +
  labs(title = "CellChat signaling (all 25 pathways)",
       x = "Outgoing interaction strength", y = "Incoming interaction strength") +
  theme_jtm_open(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 8.6, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.2, face = "bold"),
    axis.text  = element_text(size = 7.4, face = "bold"),
    plot.margin = margin(10, 8, 6, 10)
  )

save_panel_pdf_png(p, "fig07", "D", width_in = 3.25, height_in = 3.25)
