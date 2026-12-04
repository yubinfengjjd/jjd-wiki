#!/usr/bin/env Rscript
# SFig 10H: GSE134420 (15,483 cells, 18x15,483 expr_key) Cnbp+ myeloid/glycolytic module score
# across SIA_5, SIA_2, SIA_1, SIA_0 with right half-violins + inner boxplots + red dashed global median.
# Descriptive presentation (STRICT ZERO inline statistical test calls!).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
  library(gghalves)
})

root <- resolve_paper_root()
v <- readRDS(file.path(root, "data_small", "val_sc_thin.rds"))$GSE134420
ek <- v$expr_key
stopifnot(nrow(ek) == 18L, ncol(ek) == 15483L)

cond <- sub("^GSM[0-9]+_", "", as.character(v$meta$orig.ident))
ord <- c("SIA_5", "SIA_2", "SIA_1", "SIA_0")
mod_genes <- c("Cnbp", "Cd68", "Cd14", "Myc", "Eno1", "Pkm", "Ldha", "Ldhb")
score <- as.numeric(Matrix::colMeans(ek[mod_genes, , drop = FALSE]))

df <- data.table(cond = factor(cond, levels = ord), score = score)[!is.na(cond) & is.finite(score)]
df[, x_num := as.numeric(cond)]
glob_med <- median(df$score, na.rm = TRUE)

pal_sia <- c("SIA_5" = "#89B5DC", "SIA_2" = "#F1B7B1", "SIA_1" = "#B2D7A4", "SIA_0" = "#F4DF8D")

p <- ggplot(df, aes(x = x_num, y = score, fill = cond)) +
  gghalves::geom_half_violin(
    aes(group = cond), side = "r", position = position_nudge(x = 0.05),
    colour = "#222222", linewidth = 0.30, alpha = 0.80, trim = TRUE, scale = "width", width = 0.44
  ) +
  geom_boxplot(
    aes(x = x_num - 0.08, group = cond), width = 0.18, outlier.shape = NA,
    colour = "#222222", linewidth = 0.35
  ) +
  geom_hline(yintercept = glob_med, linetype = "dashed", colour = "#B83227", linewidth = 0.65) +
  scale_fill_manual(values = pal_sia, guide = "none") +
  scale_x_continuous(breaks = seq_along(ord), labels = ord, limits = c(0.50, 4.65)) +
  scale_y_continuous(breaks = pretty_breaks(n = 5)) +
  labs(title = "GSE134420", x = NULL, y = expression(bold("Cnbp"^"+" * " myeloid module"))) +
  theme_jtm_box(base_size = 8.2) +
  theme(
    plot.title = element_text(size = 9.5, face = "bold", hjust = 0.5, margin = margin(b = 3)),
    axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1, size = 7.8, face = "bold"),
    axis.text.y = element_text(size = 7.6, face = "bold"),
    axis.title.y = element_text(size = 8.2, face = "bold"),
    plot.margin = margin(4, 6, 4, 6)
  )

save_panel_pdf_png(p, "sfig10", "H", width_in = 3.25, height_in = 3.12)
