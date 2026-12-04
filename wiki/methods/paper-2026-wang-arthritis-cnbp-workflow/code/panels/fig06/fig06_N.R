#!/usr/bin/env Rscript
# Fig 6N: GSE243917 MYC/ANXA1/CD86/LYZ myeloid activation module density ridges across top 7 subtypes
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggridges)
})

root <- resolve_paper_root()
dt <- fread(file.path(root, "data_small", "val_gse243917_thin.tsv.gz"),
            select = c("ct_subtype", "expr_MYC", "expr_ANXA1", "expr_CD86", "expr_LYZ"))
dt[, sid := sub(":.*$", "", ct_subtype)]
top7 <- names(head(sort(table(dt$sid), decreasing = TRUE), 7L))
dt <- dt[sid %in% top7]
dt[, score := (expr_MYC + expr_ANXA1 + expr_CD86 + expr_LYZ) / 4]
dt[, sid := factor(sid, levels = rev(top7))]

kw_p <- kruskal.test(score ~ sid, data = dt)$p.value
q_hi <- quantile(dt$score, 0.995, na.rm = TRUE)
pal7 <- setNames(c("#D9A7AF","#B9D6EE","#F6C8DF","#8DE08D","#5A9A5E","#F8BF87","#E07B20"), top7)

p <- ggplot(dt, aes(x = score, y = sid, fill = sid)) +
  ggridges::geom_density_ridges(scale = 1.35, rel_min_height = 0.01, colour = "white", linewidth = 0.45, alpha = 0.88,
                                quantile_lines = TRUE, quantiles = 2) +
  annotate("text", x = q_hi * 0.16, y = 7.6, label = fmt_p_expr(kw_p), parse = TRUE,
           family = JTM_FONT, size = 2.9, hjust = 0, colour = "#111111") +
  scale_fill_manual(values = pal7, guide = "none") +
  scale_x_continuous(limits = c(0, q_hi * 1.05), breaks = pretty_breaks(n = 4)) +
  scale_y_discrete(expand = expansion(mult = c(0.05, 0.22))) +
  labs(title = "MYC/ANXA1/CD86/LYZ (4-gene proxy)", x = "Mean gene expression", y = NULL) +
  theme_jtm_open(base_size = 8.6) +
  theme(
    plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.y = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(8, 8, 4, 8)
  )

save_panel_pdf_png(p, "fig06", "N", width_in = 3.35, height_in = 3.65)
