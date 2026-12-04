#!/usr/bin/env Rscript
# SFig 12G: GSE82107 (Healthy vs OA) bulk NK_CD56_prov ssGSEA boxplot + jitter
# Reads exact frozen Wilcoxon P directly from data_small/s12_group_wilcox.tsv (ZERO inline stat calls!).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))
st <- fread(file.path(root, "data_small", "s12_group_wilcox.tsv"))

d <- bk[dataset == "GSE82107" & group %in% c("Healthy", "OA") & is.finite(NK_CD56_prov)]
d[, group := factor(group, levels = c("Healthy", "OA"))]
wp <- st[dataset == "GSE82107" & signature == "NK_CD56_prov" & group1 == "Healthy" & group2 == "OA", p_value][1]
p_lbl <- fmt_p_expr(wp)

yr <- range(d$NK_CD56_prov, na.rm = TRUE)
yspan <- max(diff(yr), 0.05)
y_br <- yr[2] + 0.12 * yspan
y_tx <- yr[2] + 0.22 * yspan

pal_g <- c("Healthy" = "#E7E8EC", "OA" = "#BCC8E4")
pt_g  <- c("Healthy" = "#7F8998", "OA" = "#4C6A9C")

set.seed(42)
p <- ggplot(d, aes(x = group, y = NK_CD56_prov)) +
  geom_boxplot(aes(fill = group), width = 0.50, outlier.shape = NA, colour = "#222222", linewidth = 0.48) +
  geom_jitter(aes(colour = group), width = 0.14, size = 2.0, alpha = 0.88) +
  annotate("segment", x = 1, xend = 2, y = y_br, yend = y_br, colour = "#111111", linewidth = 0.55) +
  annotate("segment", x = 1, xend = 1, y = y_br - 0.03 * yspan, yend = y_br, colour = "#111111", linewidth = 0.55) +
  annotate("segment", x = 2, xend = 2, y = y_br - 0.03 * yspan, yend = y_br, colour = "#111111", linewidth = 0.55) +
  annotate("text", x = 1.5, y = y_tx, label = p_lbl, parse = TRUE, family = JTM_FONT, size = 3.0, colour = "#111111") +
  scale_fill_manual(values = pal_g, guide = "none") +
  scale_colour_manual(values = pt_g, guide = "none") +
  scale_y_continuous(limits = c(yr[1] - 0.06 * yspan, yr[2] + 0.34 * yspan), breaks = pretty_breaks(n = 5)) +
  labs(title = "GSE82107", x = NULL, y = expression(bold("CD56"^"+" * "CD16"^"\u2212" * " NK"))) +
  theme_jtm_box(base_size = 8.6) +
  theme(
    plot.title = element_text(size = 9.4, face = "bold", hjust = 0.5, margin = margin(b = 3)),
    axis.text = element_text(size = 8.2, face = "bold"),
    axis.title.y = element_text(size = 8.6, face = "bold"),
    plot.margin = margin(4, 8, 4, 6)
  )

save_panel_pdf_png(p, "sfig12", "G", width_in = 3.95, height_in = 3.30)
