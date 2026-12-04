#!/usr/bin/env Rscript
# SFig 12H: GSE55235 (Healthy, OA, RA) bulk NK_CD56_prov ssGSEA boxplot + jitter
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

d <- bk[dataset == "GSE55235" & group %in% c("Healthy", "OA", "RA") & is.finite(NK_CD56_prov)]
d[, group := factor(group, levels = c("Healthy", "OA", "RA"))]

get_p <- function(g1, g2) st[dataset == "GSE55235" & signature == "NK_CD56_prov" & group1 == g1 & group2 == g2, p_value][1]
p_ho <- fmt_p_expr(get_p("Healthy", "OA"))
p_or <- fmt_p_expr(get_p("OA", "RA"))
p_hr <- fmt_p_expr(get_p("Healthy", "RA"))

yr <- range(d$NK_CD56_prov, na.rm = TRUE)
yspan <- max(diff(yr), 0.05)
y1 <- yr[2] + 0.10 * yspan
y2 <- yr[2] + 0.28 * yspan
y3 <- yr[2] + 0.46 * yspan
tk <- 0.03 * yspan

pal_g <- c("Healthy" = "#E7E8EC", "OA" = "#BCC8E4", "RA" = "#B7D9B4")
pt_g  <- c("Healthy" = "#7F8998", "OA" = "#4C6A9C", "RA" = "#447D44")

set.seed(42)
p <- ggplot(d, aes(x = group, y = NK_CD56_prov)) +
  geom_boxplot(aes(fill = group), width = 0.52, outlier.shape = NA, colour = "#222222", linewidth = 0.46) +
  geom_jitter(aes(colour = group), width = 0.14, size = 2.0, alpha = 0.88) +
  # Bracket 1: Healthy vs OA
  annotate("segment", x = 1, xend = 2, y = y1, yend = y1, colour = "#111111", linewidth = 0.50) +
  annotate("segment", x = 1, xend = 1, y = y1 - tk, yend = y1, colour = "#111111", linewidth = 0.50) +
  annotate("segment", x = 2, xend = 2, y = y1 - tk, yend = y1, colour = "#111111", linewidth = 0.50) +
  annotate("text", x = 1.5, y = y1 + 0.08 * yspan, label = p_ho, parse = TRUE, family = JTM_FONT, size = 2.8, colour = "#111111") +
  # Bracket 2: OA vs RA
  annotate("segment", x = 2, xend = 3, y = y2, yend = y2, colour = "#111111", linewidth = 0.50) +
  annotate("segment", x = 2, xend = 2, y = y2 - tk, yend = y2, colour = "#111111", linewidth = 0.50) +
  annotate("segment", x = 3, xend = 3, y = y2 - tk, yend = y2, colour = "#111111", linewidth = 0.50) +
  annotate("text", x = 2.5, y = y2 + 0.08 * yspan, label = p_or, parse = TRUE, family = JTM_FONT, size = 2.8, colour = "#111111") +
  # Bracket 3: Healthy vs RA
  annotate("segment", x = 1, xend = 3, y = y3, yend = y3, colour = "#111111", linewidth = 0.50) +
  annotate("segment", x = 1, xend = 1, y = y3 - tk, yend = y3, colour = "#111111", linewidth = 0.50) +
  annotate("segment", x = 3, xend = 3, y = y3 - tk, yend = y3, colour = "#111111", linewidth = 0.50) +
  annotate("text", x = 2.0, y = y3 + 0.08 * yspan, label = p_hr, parse = TRUE, family = JTM_FONT, size = 2.8, colour = "#111111") +
  scale_fill_manual(values = pal_g, guide = "none") +
  scale_colour_manual(values = pt_g, guide = "none") +
  scale_y_continuous(limits = c(yr[1] - 0.06 * yspan, yr[2] + 0.62 * yspan), breaks = pretty_breaks(n = 5)) +
  labs(title = "GSE55235", x = NULL, y = expression(bold("CD56"^"+" * "CD16"^"\u2212" * " NK"))) +
  theme_jtm_box(base_size = 8.6) +
  theme(
    plot.title = element_text(size = 9.4, face = "bold", hjust = 0.5, margin = margin(b = 3)),
    axis.text = element_text(size = 8.2, face = "bold"),
    axis.title.y = element_text(size = 8.6, face = "bold"),
    plot.margin = margin(4, 8, 4, 6)
  )

save_panel_pdf_png(p, "sfig12", "H", width_in = 4.15, height_in = 3.30)
