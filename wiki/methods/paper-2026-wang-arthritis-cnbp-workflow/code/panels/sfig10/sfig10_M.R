#!/usr/bin/env Rscript
# SFig 10M: GSE211584 myeloid Cnbp/glycolytic module score across ACLR_7d, ACLR_28d, Sham
# Descriptive violin + inner white boxplot (0 inline stat tests) with red dashed Sham median line.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
})

root <- resolve_paper_root()
v <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))$GSE211584
ek <- v$expr_key
oid <- as.character(v$meta$orig.ident)
cond <- ifelse(grepl("ACLR_7d", oid), "ACLR_7d", ifelse(grepl("ACLR_28d", oid), "ACLR_28d", "Sham"))

# Filter myeloid cells (Cd68 > 0 | Lyz2 > 0) and compute mean Cnbp+glycolytic signature from frozen expr_key
is_mye <- as.numeric(ek["Cd68", ] > 0 | ek["Lyz2", ] > 0) == 1
sig_genes <- c("Cnbp", "Cd68", "Myc", "Eno1", "Pkm", "Ldha", "Ldhb")
sig_score <- as.numeric(Matrix::colMeans(ek[sig_genes, is_mye, drop = FALSE]))

df <- data.table(
  cond = factor(cond[is_mye], levels = c("ACLR_7d", "ACLR_28d", "Sham")),
  score = sig_score
)
sham_med <- median(df[cond == "Sham", score], na.rm = TRUE)
pal_c <- c("ACLR_7d" = "#7CC47F", "ACLR_28d" = "#E68D88", "Sham" = "#8AB4E1")

p <- ggplot(df, aes(x = cond, y = score, fill = cond)) +
  geom_violin(colour = "#333333", linewidth = 0.35, alpha = 0.76, trim = TRUE, width = 0.72) +
  geom_boxplot(width = 0.20, outlier.shape = NA, fill = "white", colour = "#111111", linewidth = 0.40) +
  geom_hline(yintercept = sham_med, linetype = "dashed", colour = "#B83227", linewidth = 0.65) +
  scale_fill_manual(values = pal_c, guide = "none") +
  scale_y_continuous(breaks = pretty_breaks(n = 5)) +
  labs(title = "GSE211584", x = NULL, y = expression(bold("Cnbp"^"+" * " myeloid module"))) +
  theme_jtm_box(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 3)),
    axis.text.x = element_text(angle = 40, hjust = 1, vjust = 1, size = 8.0, face = "bold"),
    axis.text.y = element_text(size = 7.8, face = "bold"),
    axis.title.y = element_text(size = 8.4, face = "bold"),
    plot.margin = margin(4, 8, 4, 6)
  )

save_panel_pdf_png(p, "sfig10", "M", width_in = 3.68, height_in = 3.05)
