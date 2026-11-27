#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 7 Panel A (Iron Law 7 Pure Canvas · Exact 14-Col Aligned UpSet)
# Concentric 3-Circle Feature Funnel (422/382/175) + 12-Algorithm UpSet & Gene Callouts
# Round 2/2: Flat 2x2 patchwork guaranteeing 0.000pt bar<->dot vertical alignment
#            and zero tofu boxes ('/' instead of Unicode union symbol)
# Physical Size : 8.85 x 4.75 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))
source(file.path(.src_root, "panels", "fig07", "fig07_helpers.R"))

suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
  library(patchwork)
})

upset_path   <- file.path(DATA_DIR, "fig07", "fig07_feature_selection_upset.tsv")
raw_lines    <- readLines(upset_path, warn = FALSE)
funnel_lines <- raw_lines[grepl("^# FUNNEL", raw_lines)]
upset_df     <- utils::read.delim(upset_path, comment.char = "#", check.names = FALSE, stringsAsFactors = FALSE)
stopifnot(nrow(upset_df) == 175L)

get_funnel_n <- function(key, default) {
  hit <- grep(paste0(key, "="), funnel_lines, value = TRUE)
  if (length(hit) == 0L) return(default)
  as.integer(sub("[^0-9].*$", "", sub(paste0(".*", key, "="), "", hit[1])))
}
n_union  <- get_funnel_n("n_union", 422L)
n_common <- get_funnel_n("n_common_bulk", 382L)
n_stable <- get_funnel_n("n_stable_selected", 175L)
stopifnot(n_union == 422L, n_common == 382L, n_stable == 175L)

# 1. Top-left: 3 bottom-aligned concentric circles (ASCII '/' — zero tofu boxes!)
make_circle <- function(cx, cy, r, n = 160L) {
  th <- seq(0, 2 * pi, length.out = n)
  data.frame(x = cx + r * cos(th), y = cy + r * sin(th))
}
c1 <- make_circle(0, 1.00, 1.00)
c2 <- make_circle(0, 0.74, 0.74)
c3 <- make_circle(0, 0.44, 0.44)

p_venn <- ggplot() +
  geom_polygon(data = c1, aes(x, y), fill = "#94C1D0", colour = NA) +
  geom_polygon(data = c2, aes(x, y), fill = "#3B7960", colour = NA) +
  geom_polygon(data = c3, aes(x, y), fill = "#D66A35", colour = NA) +
  annotate("segment", x = 0.72, xend = 1.08, y = 0.86, yend = 0.96, colour = "#111111", linewidth = 0.65) +
  annotate("segment", x = 0.43, xend = 1.08, y = 0.42, yend = 0.42, colour = "#111111", linewidth = 0.65) +
  annotate("text", x = 0, y = 1.72, label = n_union,  colour = "white", fontface = "bold", size = f7_pt2mm(12.6)) +
  annotate("text", x = 0, y = 1.16, label = n_common, colour = "white", fontface = "bold", size = f7_pt2mm(12.6)) +
  annotate("text", x = 0, y = 0.44, label = n_stable, colour = "white", fontface = "bold", size = f7_pt2mm(12.6)) +
  annotate("text", x = 0.25, y = 2.40, label = expression(bolditalic("SPP1"^"+" * " TAMs") * bold(" markers")),
           size = f7_pt2mm(10.4), hjust = 0.5, colour = "#111111") +
  annotate("text", x = 0.25, y = 2.13, label = "(scRNA 300 / ST 152)",
           size = f7_pt2mm(9.2), hjust = 0.5, colour = "#111111") +
  annotate("text", x = 1.13, y = 0.97, label = "bulk RNA", hjust = 0, size = f7_pt2mm(9.5), fontface = "bold", colour = "#111111") +
  annotate("text", x = 1.13, y = 0.42, label = "1000\u00D780%\nstability", hjust = 0, size = f7_pt2mm(9.2),
           fontface = "bold", colour = "#111111", lineheight = 0.95) +
  coord_equal(xlim = c(-1.08, 2.35), ylim = c(-0.08, 2.62), clip = "off") +
  theme_void() +
  theme(plot.margin = margin(8, 2, 2, 6))

# 2. Collapse 22 algorithm columns into 12 algorithm families (exact UpSet counts)
alg12_mat <- data.frame(
  gene       = upset_df$gene,
  glmBoost   = as.logical(upset_df$glmBoost),
  Lasso      = as.logical(upset_df$Lasso),
  Stepglm    = as.logical(upset_df[["Stepglm[forward]"]]) | as.logical(upset_df[["Stepglm[backward]"]]) | as.logical(upset_df[["Stepglm[both]"]]),
  Enet       = apply(upset_df[, grep("^Enet\\[", colnames(upset_df)), drop = FALSE], 1, function(r) any(as.logical(r))),
  RF         = as.logical(upset_df$RF),
  SVM        = as.logical(upset_df$SVM),
  Ridge      = as.logical(upset_df$Ridge),
  plsRglm    = as.logical(upset_df$plsRglm),
  GBM        = as.logical(upset_df$GBM),
  LDA        = as.logical(upset_df$LDA),
  XGBoost    = as.logical(upset_df$XGBoost),
  NaiveBayes = as.logical(upset_df$NaiveBayes),
  stringsAsFactors = FALSE
)
alg_names <- c("glmBoost", "Lasso", "Stepglm", "Enet", "RF", "SVM", "Ridge", "plsRglm", "GBM", "LDA", "XGBoost", "NaiveBayes")

alg12_mat$combo_key <- apply(alg12_mat[, alg_names], 1, function(r) paste(alg_names[r], collapse = ";"))
combo_tbl <- alg12_mat %>%
  group_by(combo_key) %>%
  summarise(
    n_genes   = n(),
    n_algs    = sum(strsplit(first(combo_key), ";")[[1]] %in% alg_names),
    genes_all = paste(sort(gene), collapse = ", "),
    .groups   = "drop"
  ) %>%
  arrange(desc(n_genes), desc(n_algs)) %>%
  head(14) %>%
  mutate(cid = seq_len(n()))

set_tbl <- data.frame(
  alg   = factor(alg_names, levels = rev(alg_names)),
  n_set = as.integer(colSums(alg12_mat[, alg_names]))
)

mat_df <- bind_rows(lapply(seq_len(nrow(combo_tbl)), function(i) {
  mems <- strsplit(combo_tbl$combo_key[i], ";")[[1]]
  data.frame(
    cid    = i,
    alg    = factor(rev(alg_names), levels = rev(alg_names)),
    y_num  = seq_along(alg_names),
    active = rev(alg_names) %in% mems
  )
}))
seg_df <- mat_df %>%
  filter(active) %>%
  group_by(cid) %>%
  summarise(ymin = min(y_num), ymax = max(y_num), .groups = "drop") %>%
  filter(ymax > ymin)

# 3. Top-right: Intersection barplot + non-overlapping staircase gene callouts
#    Identical x-scale limits c(0.45, 14.55) & expand c(0, 0) shared with p_mat!
fmt_genes <- function(g_str, max_n = 5L) {
  gs <- trimws(strsplit(g_str, ",", fixed = TRUE)[[1]])
  if (length(gs) > max_n) paste0(paste(gs[1:max_n], collapse = ", "), ", ... (", length(gs), ")")
  else paste(gs, collapse = ", ")
}

call_idx <- c(1L, 2L, 3L, 4L, 5L, 10L, 11L, 12L)
call_y   <- c(35.8, 32.0, 28.2, 24.4, 20.6, 16.8, 13.0, 9.2)
call_df  <- data.frame(
  cid   = call_idx,
  y_bar = combo_tbl$n_genes[call_idx],
  y_txt = call_y,
  lbl   = vapply(seq_along(call_idx), function(k) {
    ci <- call_idx[k]
    pref <- if (combo_tbl$n_algs[ci] == 12L) "[All 12] " else ""
    paste0(pref, fmt_genes(combo_tbl$genes_all[ci], max_n = if (ci <= 2L) 5L else 4L))
  }, character(1)),
  stringsAsFactors = FALSE
)

X_LIM_UPSET <- c(0.45, 14.55)
bar_cols <- colorRampPalette(c("#2B6A94", "#4D8CB8", "#65A6B8", "#9ACBC2", "#D67A4B"))(nrow(combo_tbl))
p_top <- ggplot(combo_tbl, aes(x = cid, y = n_genes, fill = factor(cid))) +
  geom_col(width = 0.65) +
  geom_text(aes(label = n_genes), vjust = -0.32, size = f7_pt2mm(8.8), fontface = "bold", colour = "#111111") +
  geom_segment(data = call_df, aes(x = cid, xend = cid, y = y_bar + 2.8, yend = y_txt),
               inherit.aes = FALSE, colour = "#555555", linewidth = 0.35) +
  geom_segment(data = call_df, aes(x = cid, xend = 14.35, y = y_txt, yend = y_txt),
               inherit.aes = FALSE, colour = "#999999", linewidth = 0.30, linetype = "dotted") +
  geom_text(data = call_df, aes(x = 14.42, y = y_txt + 0.35, label = lbl),
            inherit.aes = FALSE, hjust = 1, vjust = 0, size = f7_pt2mm(7.0), colour = "#111111",
            fontface = ifelse(combo_tbl$n_algs[call_df$cid] == 12L, "bold", "plain")) +
  scale_fill_manual(values = bar_cols) +
  scale_x_continuous(limits = X_LIM_UPSET, expand = c(0, 0)) +
  scale_y_continuous(limits = c(0, 40.5), breaks = seq(0, 30, 10), expand = c(0, 0)) +
  coord_cartesian(xlim = X_LIM_UPSET, ylim = c(0, 40.5), clip = "off") +
  labs(y = "Intersection size", x = NULL) +
  f7_theme(framed = FALSE) +
  theme(
    legend.position = "none",
    axis.line.x     = element_line(colour = "#111111", linewidth = 0.90),
    axis.text.x     = element_blank(),
    axis.ticks.x    = element_blank(),
    axis.title.y    = element_text(size = 11.2, face = "bold", colour = "#111111", margin = margin(r = 3)),
    axis.text.y     = element_text(size = 9.4, colour = "#111111"),
    plot.margin     = margin(8, 6, 2, 2)
  )

# 4. Bottom-left: Reversed Set Size bars + bold 12 algorithm names
p_left <- ggplot(set_tbl, aes(x = n_set, y = alg)) +
  geom_col(fill = "#3B7960", width = 0.68) +
  scale_x_reverse(limits = c(195, 0), breaks = c(150, 100, 50, 0), expand = c(0, 0)) +
  scale_y_discrete(position = "right") +
  labs(x = "Set Size", y = NULL) +
  f7_theme(framed = FALSE) +
  theme(
    axis.line.y        = element_blank(),
    axis.ticks.y       = element_blank(),
    axis.text.y.right  = element_text(size = 9.4, face = "bold", colour = "#111111", hjust = 0.5, margin = margin(l = 3, r = 3)),
    axis.text.x        = element_text(size = 9.2, colour = "#111111"),
    axis.title.x       = element_text(size = 11.0, face = "bold", colour = "#111111", margin = margin(t = 2)),
    plot.margin        = margin(2, 2, 4, 6)
  )

# 5. Bottom-right: Connected black dot matrix (flat-aligned 1:1 with p_top!)
zebra_df <- data.frame(
  y_num = seq_along(alg_names),
  fill  = rep(c("#EFEFF2", "#FFFFFF"), length.out = length(alg_names))
)
p_mat <- ggplot() +
  geom_rect(data = zebra_df, aes(xmin = X_LIM_UPSET[1], xmax = X_LIM_UPSET[2],
                                 ymin = y_num - 0.46, ymax = y_num + 0.46, fill = I(fill))) +
  geom_segment(data = seg_df, aes(x = cid, xend = cid, y = ymin, yend = ymax),
               colour = "#111111", linewidth = 0.85) +
  geom_point(data = filter(mat_df, !active), aes(x = cid, y = y_num), colour = "#CFD4DC", size = 2.25) +
  geom_point(data = filter(mat_df, active),  aes(x = cid, y = y_num), colour = "#111111", size = 2.60) +
  scale_x_continuous(limits = X_LIM_UPSET, expand = c(0, 0)) +
  scale_y_continuous(limits = c(0.45, length(alg_names) + 0.55), expand = c(0, 0)) +
  coord_cartesian(xlim = X_LIM_UPSET, ylim = c(0.45, length(alg_names) + 0.55), clip = "off") +
  theme_void() +
  theme(plot.margin = margin(2, 6, 4, 2))

# Flat 2x2 patchwork grid guarantees column-2 panels (p_top & p_mat) align to 0.000 pt!
p_A <- p_venn + p_top + p_left + p_mat +
  plot_layout(ncol = 2, widths = c(0.35, 0.65), heights = c(0.49, 0.51))

export_panel_ggplot(p_A, "fig07", "A", width_in = 8.85, height_in = 4.75, dpi = 300L)
rm(list = ls()); gc()
