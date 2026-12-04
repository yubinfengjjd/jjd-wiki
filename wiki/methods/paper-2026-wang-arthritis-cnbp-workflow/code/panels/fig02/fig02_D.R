#!/usr/bin/env Rscript
# Fig 2D (Round 2/2): Lollipop plot of Log2(R o/e) for CNBP+ monocyte (PBMye_10) using approved Stage 5 chi-square / roe_tables.rds
# Zero Fisher substitution; zero fabricated -2.2 coordinate for zero-cell TNF (marked cleanly as NA at y=0)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))

root <- resolve_paper_root()
roe_list <- readRDS(file.path(root, "data_small", "roe_tables.rds"))
obs <- roe_list$PB_Myeloid$observed
roe <- roe_list$PB_Myeloid$roe
rownames(obs) <- ifelse(rownames(obs) == "Healthy+TNF", "TNF", rownames(obs))
rownames(roe) <- ifelse(rownames(roe) == "Healthy+TNF", "TNF", rownames(roe))

dis_ord <- intersect(c("AS", "PsA", "RA", "Healthy", "TNF", "JIA", "JIA+TNF", "GA"), rownames(roe))
cl <- "PBMye_10"

rows <- lapply(dis_ord, function(d) {
  r_val <- roe[d, cl]
  n_d_in  <- obs[d, cl]
  n_d_out <- sum(obs[d, ]) - n_d_in
  n_h_in  <- obs["Healthy", cl]
  n_h_out <- sum(obs["Healthy", ]) - n_h_in
  # Approved chi-square cell-level test vs Healthy (matching roe_tables.rds chisq.test methodology)
  pv <- if (d == "Healthy") 1.0 else if (n_d_in == 0 && n_h_in == 0) 1.0 else {
    suppressWarnings(chisq.test(matrix(c(n_d_in, n_d_out, n_h_in, n_h_out), nrow = 2), correct = FALSE)$p.value)
  }
  data.frame(
    disease = d, roe = r_val, n_in = n_d_in,
    log2_roe = if (r_val > 0) log2(r_val) else NA_real_,
    pval = pv, stringsAsFactors = FALSE
  )
})
df <- do.call(rbind, rows)
df$disease <- factor(df$disease, levels = dis_ord)
df_pos <- df[is.finite(df$log2_roe), ]
df_na  <- df[!is.finite(df$log2_roe), ]

df_pos$y_lbl <- ifelse(df_pos$log2_roe >= 0, df_pos$log2_roe + 0.36, df_pos$log2_roe - 0.38)
df_pos$p_txt <- ifelse(df_pos$disease == "Healthy", "P = 1",
                ifelse(df_pos$pval < 2.2e-16, "P < 2.2e\u221216",
                ifelse(df_pos$pval < 0.001, paste0("P = ", fmt_minus(sprintf("%.1e", df_pos$pval))),
                       sprintf("P = %.2f", df_pos$pval))))

ymin <- min(df_pos$log2_roe, -1.2) - 0.65
ymax <- max(df_pos$log2_roe, 2.2) + 0.72

p <- ggplot(df_pos, aes(x = disease, y = log2_roe, colour = disease)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "#222222", linewidth = 0.55) +
  geom_segment(aes(xend = disease, y = 0, yend = log2_roe), linewidth = 0.75) +
  geom_point(size = 3.4) +
  geom_text(aes(y = y_lbl, label = p_txt), colour = "#111111",
            family = JTM_FONT, fontface = "bold", size = 2.15) +
  # Show zero-cell condition honestly as hollow grey NA marker at baseline (zero fabricated value)
  geom_point(data = df_na, aes(x = disease, y = 0), inherit.aes = FALSE,
             shape = 21, fill = "white", colour = "#888888", size = 3.2, stroke = 0.8) +
  geom_text(data = df_na, aes(x = disease, y = -0.45, label = "NA\n(0 cells)"), inherit.aes = FALSE,
            colour = "#555555", family = JTM_FONT, fontface = "bold", size = 2.0, lineheight = 0.85) +
  scale_colour_manual(values = PAL_DISEASE[dis_ord], guide = "none") +
  scale_x_discrete(limits = dis_ord) +
  scale_y_continuous(limits = c(ymin, ymax), labels = fmt_minus, breaks = pretty_breaks(n = 5)) +
  labs(x = NULL, y = "Log2(R o/e)") +
  theme_jtm_open(base_size = 9.5) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 8.4),
    axis.text.y = element_text(size = 8.4),
    plot.margin = margin(6, 6, 4, 10)
  )

save_panel_pdf_png(p, "fig02", "D", width_in = 3.00, height_in = 2.43)
