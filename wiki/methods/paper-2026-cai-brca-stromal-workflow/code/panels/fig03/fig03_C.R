# Atomic Panel Script: Fig 3C — TCGA-BRCA (01A, n=1,081) 8 immune checkpoint grouped boxplots [T3 R2 Same-Source]
# Native pkg: ggplot2 (L1)
# STRICT SAME-SOURCE RULE (BLOCKER 1): reads ONLY fig3c_primary_sample_groups.tsv (8-checkpoint-excluded BayesPrism
# split lpFib_group_no8 + *_log2cpm1) and live-asserts exact Wilcoxon + BH-FDR parity (<1e-12) vs fig3c_checkpoint_primary.tsv.

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

suppressPackageStartupMessages({
  library(cowplot)
})

genes_order <- c("PDCD1", "CTLA4", "HAVCR2", "CD274", "ICOS", "TNFRSF4", "TIGIT", "CD276")

grp_df <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "fig3c_primary_sample_groups.tsv"),
                     check.names = FALSE, stringsAsFactors = FALSE)
prim   <- read.delim(file.path(PAPER_ROOT, "data_small", "tables", "fig3c_checkpoint_primary.tsv"),
                     check.names = FALSE, stringsAsFactors = FALSE)

stopifnot(nrow(grp_df) == 1081L, all(c("sample", "lpFib_group_no8") %in% colnames(grp_df)))

grp_vec <- factor(
  ifelse(grp_df$lpFib_group_no8 == "lpFib_high", "high", "low"),
  levels = c("low", "high")
)
stopifnot(sum(grp_vec == "high") == 540L, sum(grp_vec == "low") == 541L)

# Live recompute of all 8 Wilcoxon rank-sum P & 8-gene BH-FDR Q directly from plotted data
live_p <- vapply(genes_order, function(g) {
  col_nm <- paste0(g, "_log2cpm1")
  stopifnot(col_nm %in% colnames(grp_df))
  v <- as.numeric(grp_df[[col_nm]])
  suppressWarnings(stats::wilcox.test(v[grp_vec == "high"], v[grp_vec == "low"])$p.value)
}, numeric(1))
live_q <- stats::p.adjust(live_p, method = "BH")
names(live_q) <- genes_order

prim_ord <- prim[match(genes_order, prim$gene), , drop = FALSE]
max_p_diff <- max(abs(live_p - as.numeric(prim_ord$wilcox_p)))
max_q_diff <- max(abs(live_q - as.numeric(prim_ord$p_adj_BH)))
cat(sprintf("[VERIFY fig03_C] same-source live assert: max_p_diff=%.3e, max_q_diff=%.3e\n", max_p_diff, max_q_diff))
stopifnot(max_p_diff < 1e-12, max_q_diff < 1e-12)

p_to_star <- function(q) {
  if (is.na(q)) return("ns")
  if (q < 1e-4) return("****")
  if (q < 1e-3) return("***")
  if (q < 1e-2) return("**")
  if (q < 0.05) return("*")
  "ns"
}

pal_lh <- c("low" = "#1B9E77", "high" = "#D95F02")

make_box <- function(g) {
  vals <- as.numeric(grp_df[[paste0(g, "_log2cpm1")]])
  d <- data.frame(group = grp_vec, expr = vals)
  star_txt <- p_to_star(live_q[[g]])
  ymax <- max(vals, na.rm = TRUE)
  ggplot(d, aes(x = group, y = expr, fill = group)) +
    geom_boxplot(
      width = 0.62, colour = "#111111", linewidth = 0.48,
      outlier.shape = 16, outlier.size = 0.75, outlier.colour = "#111111",
      fatten = 1.8
    ) +
    annotate("text", x = 1.5, y = ymax * 1.03, label = star_txt,
             size = ifelse(star_txt == "ns", 2.7, 3.4),
             fontface = ifelse(star_txt == "ns", "plain", "bold"),
             colour = "#111111") +
    scale_fill_manual(values = pal_lh) +
    scale_y_continuous(expand = expansion(mult = c(0.04, 0.14))) +
    labs(title = g, x = NULL, y = "Expression") +
    theme_classic(base_size = 9.0) +
    theme(
      plot.title = element_text(hjust = 0.5, size = 9.5, colour = "#111111", margin = margin(b = 2)),
      axis.line = element_line(colour = "#111111", linewidth = 0.45),
      axis.ticks = element_line(colour = "#111111", linewidth = 0.45),
      axis.text = element_text(size = 8.0, colour = "#111111"),
      axis.title.y = element_text(size = 8.4, colour = "#111111", margin = margin(r = 2)),
      legend.position = "none",
      plot.margin = margin(2, 4, 2, 3)
    )
}

plist <- lapply(genes_order, make_box)
p_all <- plot_grid(plotlist = plist, ncol = 4, nrow = 2)

save_panel_outputs(plot_obj = p_all, fig_id = "fig03", panel_id = "C", width_in = 5.62, height_in = 2.52)
cat("[DONE] fig03_C (T3 R2 same-source verified)\n")
