#!/usr/bin/env Rscript
# SFig 5E: GSE93272 (n=275: Healthy n=43 vs RA n=232) CNBP+ monocyte bulk ssGSEA boxplot + jitter + exact Wilcoxon P
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
bk <- fread(file.path(root, "data_small", "s12_bulk_scores.tsv"))[dataset == "GSE93272" & group %in% c("Healthy", "RA") & !is.na(PB_CNBP_mono)]
wx <- fread(file.path(root, "data_small", "s12_group_wilcox.tsv"))[dataset == "GSE93272" & signature == "PB_CNBP_mono"]
bk[, group := factor(group, levels = c("Healthy", "RA"))]

pval <- if (nrow(wx) >= 1L) as.numeric(wx$p_value[1]) else suppressWarnings(wilcox.test(PB_CNBP_mono ~ group, data = bk)$p.value)
yr <- range(bk$PB_CNBP_mono, na.rm = TRUE)
yspan <- max(diff(yr), 0.05)
yb <- yr[2] + 0.08 * yspan
tk <- 0.03 * yspan

pal_g <- c("Healthy" = "#8AB4D8", "RA" = "#5FA868")
set.seed(42)
p <- ggplot(bk, aes(x = group, y = PB_CNBP_mono, fill = group, colour = group)) +
  geom_jitter(width = 0.24, size = 1.15, alpha = 0.55) +
  geom_boxplot(width = 0.50, outlier.shape = NA, colour = "#222222", alpha = 0.40, linewidth = 0.48) +
  annotate("segment", x = c(1, 1, 2), xend = c(2, 1, 2), y = c(yb, yb, yb), yend = c(yb, yb - tk, yb - tk),
           colour = "#222222", linewidth = 0.40) +
  annotate("text", x = 1.5, y = yb + 0.06 * yspan, label = fmt_p_expr(pval), parse = TRUE,
           family = JTM_FONT, size = 2.65, colour = "#111111") +
  scale_fill_manual(values = pal_g, guide = "none") +
  scale_colour_manual(values = pal_g, guide = "none") +
  scale_y_continuous(breaks = pretty_breaks(n = 5)) +
  coord_cartesian(ylim = c(yr[1] - 0.05 * yspan, yr[2] + 0.22 * yspan)) +
  labs(title = "GSE93272", x = NULL, y = expression(bold("CNBP"^"+"*" monocyte"))) +
  theme_jtm_box(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text  = element_text(size = 8.0, face = "bold"),
    axis.title = element_text(size = 8.4, face = "bold"),
    plot.margin = margin(8, 8, 6, 10)
  )

save_panel_pdf_png(p, "sfig05", "E", width_in = 3.40, height_in = 4.10)
