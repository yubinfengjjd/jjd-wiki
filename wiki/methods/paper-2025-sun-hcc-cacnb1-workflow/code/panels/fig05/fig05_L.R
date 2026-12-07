# src/panels/fig05/fig05_L.R — 11-curve empirical ROC (Combine AUC=0.9807 + 10 metabolic features, ZERO synthetic CI)
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))
source(file.path(p_root, "src", "theme_tokens_wave2.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig05_top10_roc_curves.tsv"), check.names = FALSE)
auc_comb <- df$auc[df$feature == "Combine"][1]
other_feats <- sort(setdiff(unique(df$feature), "Combine"))
feat_levels <- c("Combine", other_feats)

df$feature <- factor(df$feature, levels = feat_levels)
df <- df[order(df$feature, df$fpr, df$tpr), , drop = FALSE]

pal_11 <- c(
  Combine = "#F59B00",
  setNames(c("#E55353", "#C58917", "#6EA828", "#2EA043", "#1F9E89",
             "#2A9DF4", "#6B8EFA", "#9D6BFF", "#D957CC", "#E84B8A"), other_feats)
)
lwd_11 <- c(Combine = 1.35, setNames(rep(0.68, length(other_feats)), other_feats))
lbl_11 <- c(Combine = sprintf("Combine (AUC = %.4f)", auc_comb), setNames(other_feats, other_feats))

p <- ggplot(df, aes(x = fpr, y = tpr, colour = feature, linewidth = feature)) +
  geom_path(alpha = 0.92) +
  annotate("segment", x = 0.27, y = 0.53, xend = 0.13, yend = 0.89,
           colour = INK_BLACK, linewidth = 0.80,
           arrow = grid::arrow(length = unit(4.5, "pt"), type = "closed")) +
  scale_colour_manual(values = pal_11, labels = lbl_11, name = NULL) +
  scale_linewidth_manual(values = lwd_11, labels = lbl_11, name = NULL) +
  scale_x_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0)) +
  scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), labels = sprintf("%.2f", seq(0, 1, 0.25)), expand = c(0.02, 0)) +
  coord_equal() +
  labs(x = "False positive fraction", y = "True positive fraction") +
  theme_sun_box() +
  theme(
    panel.grid.major = element_line(colour = "#EBEBEB", linewidth = 0.30),
    axis.title = element_text(size = 8.8, colour = INK_BLACK),
    axis.text  = element_text(size = 7.4, colour = INK_BLACK),
    legend.position = c(0.65, 0.28),
    legend.background = element_rect(fill = alpha("white", 0.92), colour = NA),
    legend.key.height = unit(5.8, "pt"),
    legend.key.width  = unit(8.0, "pt"),
    legend.text = element_text(size = 5.0, colour = INK_BLACK),
    legend.margin = margin(1, 2, 1, 2),
    plot.margin = margin(12, 4, 4, 12)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig05", "fig05_L.pdf"), 2.64, 2.98)
