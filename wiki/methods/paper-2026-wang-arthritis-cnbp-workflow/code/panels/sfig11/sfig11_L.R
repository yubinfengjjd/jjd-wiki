#!/usr/bin/env Rscript
# SFig 11L: PB NK/cytotoxic subcluster R(o/e) multi-line plot across 8 frozen diseases
# Reads frozen chisq_p directly from roe_tables.rds$PB_TNK$chisq_p (STRICT ZERO inline stat calls!).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
roe_obj <- readRDS(file.path(root, "data_small", "roe_tables.rds"))$PB_TNK
roe <- roe_obj$roe
p_val <- as.numeric(roe_obj$chisq_p)
p_lbl <- if (is.na(p_val) || p_val < 2.2e-16) {
  sprintf('paste(bold("Global %d\u00D7%d "), chi^2, bold(" "), bolditalic("P"), bold(" < 2.2e\u221216"))', nrow(roe), ncol(roe))
} else {
  sprintf('paste(bold("Global %d\u00D7%d "), chi^2, bold(" "), bolditalic("P"), bold(" = %.2e"))', nrow(roe), ncol(roe), p_val)
}

dis_ord <- c("AS", "GA", "Healthy", "JIA", "JIA+TNF", "PsA", "RA", "Healthy+TNF")
keep_cl <- c("PBNK_3", "PBNK_2", "PBNK_7")
cl_lbl <- c("PBNK_3" = "FCGR3A+NCAM1+ NK", "PBNK_2" = "CD8A+NKG7+ T", "PBNK_7" = "NKG7+GZMB+ T/NK")

dt <- as.data.table(as.table(roe[dis_ord, keep_cl, drop = FALSE]))
setnames(dt, c("disease", "subcluster", "val"))
dt[, val := as.numeric(val)]
dt[, disease := factor(disease, levels = dis_ord)]
dt[, label := factor(unname(cl_lbl[subcluster]), levels = unname(cl_lbl[keep_cl]))]

pal_3 <- c("FCGR3A+NCAM1+ NK" = "#89B4DF", "CD8A+NKG7+ T" = "#A4D49C", "NKG7+GZMB+ T/NK" = "#E6A39E")
shp_3 <- c("FCGR3A+NCAM1+ NK" = 15, "CD8A+NKG7+ T" = 16, "NKG7+GZMB+ T/NK" = 17)
lbl_expr <- make_sup_expr_vec(levels(dt$label), bold_face = TRUE)
names(lbl_expr) <- levels(dt$label)

ymax <- max(dt$val, na.rm = TRUE)

p <- ggplot(dt, aes(x = disease, y = val, colour = label, shape = label, group = label)) +
  geom_hline(yintercept = 1, linetype = "dashed", colour = "#888888", linewidth = 0.50) +
  geom_line(linewidth = 0.85) +
  geom_point(size = 2.8) +
  annotate("text", x = 4.5, y = ymax * 1.15, label = p_lbl, parse = TRUE,
           family = JTM_FONT, size = 3.0, colour = "#111111") +
  scale_colour_manual(values = pal_3, labels = lbl_expr, name = NULL) +
  scale_shape_manual(values = shp_3, labels = lbl_expr, name = NULL) +
  scale_y_continuous(limits = c(0, ymax * 1.26), breaks = pretty_breaks(n = 5)) +
  labs(x = NULL, y = "R(o/e)") +
  theme_jtm_box(base_size = 8.2) +
  theme(
    axis.text.x = element_text(angle = 40, hjust = 1, vjust = 1, size = 7.4, face = "bold"),
    axis.text.y = element_text(size = 7.6, face = "bold"),
    axis.title.y = element_text(size = 8.4, face = "bold"),
    legend.position = "bottom",
    legend.text = element_text(size = 7.0, face = "bold"),
    legend.margin = margin(0, 0, 0, 0),
    plot.margin = margin(4, 6, 2, 4)
  )

save_panel_pdf_png(p, "sfig11", "L", width_in = 4.10, height_in = 3.10)
