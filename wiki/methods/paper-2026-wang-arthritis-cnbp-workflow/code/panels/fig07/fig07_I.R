#!/usr/bin/env Rscript
# Fig 7I: Disease Ro/e multi-line profile across AS, OA, PsA, RA for CD56+CD16- NK, RGS10+ T, IL7R+ T
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
roe_mat <- readRDS(file.path(root, "data_small", "roe_tables.rds"))$Synovium_TNK$roe

dis_ord <- c("AS", "OA", "PsA", "RA")
cls_keep <- c("SynTNK_4", "SynTNK_2", "SynTNK_0")
cls_disp <- c("SynTNK_4" = "CD56+CD16- NK", "SynTNK_2" = "RGS10+ T", "SynTNK_0" = "IL7R+ T")

df <- rbindlist(lapply(cls_keep, function(cl) {
  data.table(
    disease = dis_ord,
    cluster = cl,
    roe = as.numeric(roe_mat[dis_ord, cl])
  )
}))
df[, disease := factor(disease, levels = dis_ord)]
df[, cluster := factor(cluster, levels = cls_keep)]

pal_3 <- c("SynTNK_4" = "#7FA9D6", "SynTNK_2" = "#D8898C", "SynTNK_0" = "#A6C994")
shp_3 <- c("SynTNK_4" = 15, "SynTNK_2" = 17, "SynTNK_0" = 16)
lbl_3 <- make_sup_expr_vec(unname(cls_disp[cls_keep]), bold_face = TRUE)
names(lbl_3) <- cls_keep

p <- ggplot(df, aes(x = disease, y = roe, group = cluster, colour = cluster, shape = cluster)) +
  geom_line(linewidth = 0.85) +
  geom_point(size = 3.0) +
  scale_colour_manual(values = pal_3, labels = lbl_3, name = NULL) +
  scale_shape_manual(values = shp_3, labels = lbl_3, name = NULL) +
  scale_y_continuous(limits = c(0, max(df$roe, 1.5) * 1.12), breaks = pretty_breaks(n = 4)) +
  labs(title = "R(o/e)", x = NULL, y = NULL) +
  theme_jtm_open(base_size = 8.6) +
  theme(
    plot.title = element_text(size = 9.0, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text = element_text(size = 8.0, face = "bold"),
    legend.position = "right",
    legend.key.height = unit(4.0, "mm"),
    legend.text = element_text(family = JTM_FONT, face = "bold", size = 7.8),
    plot.margin = margin(8, 4, 6, 12)
  )

save_panel_pdf_png(p, "fig07", "I", width_in = 4.65, height_in = 2.55)
