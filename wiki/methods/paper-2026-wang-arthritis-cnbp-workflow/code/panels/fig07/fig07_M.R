#!/usr/bin/env Rscript
# Fig 7M: GSE89408 (n=202) bulk 25-gene CD56+CD16- NK ssGSEA horizontal boxplot + jitter + exact right-side Wilcoxon brackets
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))
wx <- fread(file.path(root, "data_small", "s12_group_wilcox.tsv"))

dt <- bk[dataset == "GSE89408" & group %in% c("Healthy", "OA", "RA") & is.finite(NK_CD56_prov)]
dt[, group := factor(group, levels = c("Healthy", "OA", "RA"))]

get_p <- function(g1, g2) {
  r <- wx[dataset == "GSE89408" & signature == "NK_CD56_prov" & ((group1 == g1 & group2 == g2) | (group1 == g2 & group2 == g1))]
  if (nrow(r) >= 1L) return(as.numeric(r$p_value[1]))
  suppressWarnings(wilcox.test(dt[group == g1]$NK_CD56_prov, dt[group == g2]$NK_CD56_prov)$p.value)
}
p_ho <- get_p("Healthy", "OA")
p_or <- get_p("OA", "RA")
p_hr <- get_p("Healthy", "RA")

pal_g <- c("Healthy" = "#7F8C9B", "OA" = "#7B9BC4", "RA" = "#4B8E5B")
xr <- range(dt$NK_CD56_prov, na.rm = TRUE)
xspan <- diff(xr)
b1 <- xr[2] + 0.05 * xspan
b2 <- xr[2] + 0.34 * xspan
tk <- 0.022 * xspan

set.seed(42)
p <- ggplot(dt, aes(x = group, y = NK_CD56_prov)) +
  geom_jitter(aes(colour = group), width = 0.22, size = 1.05, alpha = 0.72) +
  geom_boxplot(width = 0.48, outlier.shape = NA, fill = scales::alpha("white", 0.55), colour = "#222222", linewidth = 0.42) +
  # Healthy vs OA bracket
  annotate("segment", x = 1, xend = 2, y = b1, yend = b1, linewidth = 0.42, colour = "#222222") +
  annotate("segment", x = 1, xend = 1, y = b1 - tk, yend = b1, linewidth = 0.42, colour = "#222222") +
  annotate("segment", x = 2, xend = 2, y = b1 - tk, yend = b1, linewidth = 0.42, colour = "#222222") +
  annotate("text", x = 1.5, y = b1 + 0.025 * xspan, label = fmt_p_expr(p_ho), parse = TRUE,
           hjust = 0, family = JTM_FONT, size = 2.45, colour = "#111111") +
  # OA vs RA bracket
  annotate("segment", x = 2, xend = 3, y = b1, yend = b1, linewidth = 0.42, colour = "#222222") +
  annotate("segment", x = 3, xend = 3, y = b1 - tk, yend = b1, linewidth = 0.42, colour = "#222222") +
  annotate("text", x = 2.5, y = b1 + 0.025 * xspan, label = fmt_p_expr(p_or), parse = TRUE,
           hjust = 0, family = JTM_FONT, size = 2.45, colour = "#111111") +
  # Healthy vs RA outer bracket
  annotate("segment", x = 1, xend = 3, y = b2, yend = b2, linewidth = 0.42, colour = "#222222") +
  annotate("segment", x = 1, xend = 1, y = b2 - tk, yend = b2, linewidth = 0.42, colour = "#222222") +
  annotate("segment", x = 3, xend = 3, y = b2 - tk, yend = b2, linewidth = 0.42, colour = "#222222") +
  annotate("text", x = 2.0, y = b2 + 0.025 * xspan, label = fmt_p_expr(p_hr), parse = TRUE,
           hjust = 0, family = JTM_FONT, size = 2.45, colour = "#111111") +
  scale_colour_manual(values = pal_g, guide = "none") +
  scale_y_continuous(limits = c(xr[1] - 0.04 * xspan, xr[2] + 0.72 * xspan), breaks = pretty_breaks(n = 4)) +
  coord_flip() +
  labs(title = "GSE89408", x = NULL, y = expression(bold("CD56"^"+"*"CD16"^"\u2212"*" NK"))) +
  theme_jtm_open(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 9.0, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text  = element_text(size = 7.8, face = "bold"),
    axis.title = element_text(size = 8.2, face = "bold"),
    plot.margin = margin(10, 6, 4, 8)
  )

save_panel_pdf_png(p, "fig07", "M", width_in = 5.00, height_in = 2.55)
