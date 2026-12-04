#!/usr/bin/env Rscript
# Fig 2C (Round 2/2): Donor-deduplicated CNBP+ monocyte (PBMye_10) proportion across Arthritis, TNF, Healthy
# Rigorously respects paired donor_id structure:
# - TNF (Healthy+TNF, n=2) vs Healthy (n=7) shares paired GSE205095 donors (PACH14, PACH22) -> NEVER unpaired Wilcoxon; marked n=2 paired (descriptive)
# - Arthritis deduplicated to n=39 unique donors (averaging repeated JIA/JIA+TNF within 6 GSE205095 donors)
# - Arthritis (n=39) vs Healthy (n=7) is 100% disjoint independent donors -> exact two-tailed Wilcoxon rank-sum test
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
dp <- fread(file.path(root, "data_small", "donor_prop_by_cluster.tsv"))
sub <- dp[compartment == "PB_Myeloid" & cluster == "PBMye_10"]
sub[, grp := ifelse(disease == "Healthy", "Healthy",
             ifelse(disease %in% c("Healthy+TNF", "TNF"), "TNF", "Arthritis"))]

# Deduplicate to 1 observation per unique donor_id per group (no repeated-donor pseudoreplication!)
agg <- sub[, .(prop = mean(prop)), by = .(grp, donor_id)]
n_arth <- sum(agg$grp == "Arthritis")
n_tnf  <- sum(agg$grp == "TNF")
n_hlth <- sum(agg$grp == "Healthy")

lbl_map <- c(
  "Healthy"   = sprintf("Healthy\n(n=%d)", n_hlth),
  "TNF"       = sprintf("TNF\n(n=%d)", n_tnf),
  "Arthritis" = sprintf("Arthritis\n(n=%d)", n_arth)
)
agg[, grp_lbl := factor(lbl_map[grp], levels = unname(lbl_map[c("Healthy", "TNF", "Arthritis")]))]

# Verify zero donor overlap between Arthritis and Healthy before unpaired Wilcoxon
stopifnot(length(intersect(agg[grp == "Arthritis"]$donor_id, agg[grp == "Healthy"]$donor_id)) == 0L)
p_ah <- suppressWarnings(wilcox.test(agg[grp == "Arthritis"]$prop, agg[grp == "Healthy"]$prop)$p.value)

pal_c <- setNames(c("#6C9BD2", "#7BC27F", "#C86B6B"), unname(lbl_map[c("Healthy", "TNF", "Arthritis")]))

xmax <- max(agg$prop, na.rm = TRUE)
if (!is.finite(xmax) || xmax <= 0) xmax <- 0.06
b1 <- xmax * 1.10
b2 <- xmax * 1.56
tick_w <- xmax * 0.04

br_df <- data.frame(
  x  = c(b1, b1, b2),
  y1 = c(2.06, 1.00, 1.00),
  y2 = c(3.00, 1.94, 3.00)
)

set.seed(42)
p <- ggplot(agg, aes(x = prop, y = grp_lbl, colour = grp_lbl)) +
  geom_boxplot(width = 0.54, fill = "white", outlier.shape = NA, linewidth = 0.55) +
  geom_jitter(height = 0.14, width = 0, size = 1.05, alpha = 0.85) +
  geom_segment(data = br_df, aes(x = x, xend = x, y = y1, yend = y2), inherit.aes = FALSE, colour = "#222222", linewidth = 0.42) +
  geom_segment(data = br_df, aes(x = x - tick_w, xend = x, y = y1, yend = y1), inherit.aes = FALSE, colour = "#222222", linewidth = 0.42) +
  geom_segment(data = br_df, aes(x = x - tick_w, xend = x, y = y2, yend = y2), inherit.aes = FALSE, colour = "#222222", linewidth = 0.42) +
  annotate("text", x = b1 + xmax * 0.03, y = 2.52, label = "n = 2\n(desc.)", hjust = 0, size = 2.25,
           family = JTM_FONT, fontface = "bold", lineheight = 0.85, colour = "#111111") +
  annotate("text", x = b1 + xmax * 0.03, y = 1.48, label = "n = 2\npaired", hjust = 0, size = 2.25,
           family = JTM_FONT, fontface = "bold", lineheight = 0.85, colour = "#111111") +
  annotate("text", x = b2 + xmax * 0.03, y = 2.00, label = fmt_p_expr(p_ah), parse = TRUE,
           hjust = 0, size = 2.45, family = JTM_FONT, colour = "#111111") +
  scale_colour_manual(values = pal_c, guide = "none") +
  scale_x_continuous(limits = c(0, xmax * 2.18), breaks = c(0, 0.02, 0.04), expand = c(0.02, 0)) +
  labs(title = expression(bold("CNBP"^"+"*" monocyte")), x = "Proportion", y = NULL) +
  theme_jtm_open(base_size = 9.2) +
  theme(
    plot.title = element_text(size = 9.8, face = "bold", hjust = 0.30, margin = margin(b = 2)),
    axis.text.y = element_text(size = 7.8, lineheight = 0.86),
    axis.text.x = element_text(size = 8.4),
    plot.margin = margin(6, 4, 4, 10)
  )

save_panel_pdf_png(p, "fig02", "C", width_in = 3.00, height_in = 1.75)
