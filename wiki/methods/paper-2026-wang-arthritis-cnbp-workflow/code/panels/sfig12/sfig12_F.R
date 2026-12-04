#!/usr/bin/env Rscript
# SFig 12F: Synovium NK (SynTNK_4, n=1,373) honest proxy strata (NCAM1+ NK, XCL1+KLRD1+ NK, Other NK)
# marker expression profiles (NCAM1, KLRD1 top violins; XCL1, IL7R bottom densities).
# Strict scientific honesty: ZERO CD16+ phenotype claim (FCGR3A absent from 8-cohort intersection).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
df <- fread(file.path(root, "data_small", "s_wave2to4_syn_tnk_contract.tsv.gz"),
            select = c("subcluster", "NCAM1", "KLRD1", "XCL1", "IL7R"))
df <- df[subcluster == "SynTNK_4"]
df[, stratum := ifelse(NCAM1 > 0, "NCAM1+ NK",
                ifelse(XCL1 > 0 & KLRD1 > 0, "XCL1+KLRD1+ NK", "Other NK"))]
ord <- c("NCAM1+ NK", "XCL1+KLRD1+ NK", "Other NK")
df[, stratum := factor(stratum, levels = rev(ord))]

pal_s <- c("NCAM1+ NK" = "#E6A89E", "XCL1+KLRD1+ NK" = "#A4D498", "Other NK" = "#89B4DF")
y_expr <- make_sup_expr_vec(rev(ord), bold_face = TRUE)
names(y_expr) <- rev(ord)

dt_top <- rbind(
  df[, .(stratum, gene = "NCAM1", expr = as.numeric(NCAM1))],
  df[, .(stratum, gene = "KLRD1", expr = as.numeric(KLRD1))]
)
dt_top[, gene := factor(gene, levels = c("NCAM1", "KLRD1"))]

p_top <- ggplot(dt_top, aes(x = expr, y = stratum, fill = stratum)) +
  geom_violin(scale = "width", trim = TRUE, colour = "#333333", linewidth = 0.32, alpha = 0.82) +
  facet_wrap(~ gene, ncol = 2, scales = "free_x") +
  scale_fill_manual(values = pal_s, guide = "none") +
  scale_y_discrete(labels = y_expr) +
  scale_x_continuous(breaks = pretty_breaks(n = 3)) +
  labs(x = "Expression", y = NULL) +
  theme_jtm_open(base_size = 7.8) +
  theme(
    strip.background = element_blank(),
    strip.text = element_text(size = 8.4, face = "bold", colour = "#111111"),
    axis.text.y = element_text(size = 7.4, face = "bold"),
    axis.text.x = element_text(size = 7.2, face = "bold"),
    axis.title.x = element_text(size = 7.8, face = "bold"),
    plot.margin = margin(2, 4, 3, 2)
  )

dt_bot <- rbind(
  df[, .(stratum = factor(as.character(stratum), levels = ord), gene = "XCL1", expr = as.numeric(XCL1))],
  df[, .(stratum = factor(as.character(stratum), levels = ord), gene = "IL7R", expr = as.numeric(IL7R))]
)
dt_bot[, gene := factor(gene, levels = c("XCL1", "IL7R"))]

p_bot <- ggplot(dt_bot, aes(x = expr, fill = stratum, colour = stratum)) +
  geom_density(alpha = 0.65, linewidth = 0.35, adjust = 1.2) +
  facet_grid(stratum ~ gene, scales = "free") +
  scale_fill_manual(values = pal_s, guide = "none") +
  scale_colour_manual(values = pal_s, guide = "none") +
  scale_x_continuous(breaks = pretty_breaks(n = 3)) +
  labs(x = "Expression", y = NULL) +
  theme_jtm_open(base_size = 7.6) +
  theme(
    strip.background = element_blank(),
    strip.text.x = element_text(size = 8.4, face = "bold", colour = "#111111"),
    strip.text.y = element_text(size = 6.6, face = "bold", angle = 0, colour = "#111111"),
    axis.text.y = element_blank(),
    axis.ticks.y = element_blank(),
    axis.line.y = element_blank(),
    axis.text.x = element_text(size = 7.0, face = "bold"),
    axis.title.x = element_text(size = 7.8, face = "bold"),
    panel.spacing.y = unit(1.2, "mm"),
    plot.margin = margin(2, 4, 2, 2)
  )

p_all <- (p_top / p_bot) + plot_layout(heights = c(0.48, 0.52)) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig12", "F", width_in = 4.48, height_in = 3.15)
