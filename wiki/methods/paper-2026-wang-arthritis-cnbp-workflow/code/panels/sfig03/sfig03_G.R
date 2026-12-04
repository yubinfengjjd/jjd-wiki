#!/usr/bin/env Rscript
# SFig 3G: Integrated synovial T/NK cells per-cluster ROGUE boxplot at resolution 0.5 (rogue_res_list.rds)
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(data.table))

root <- resolve_paper_root()
rl <- readRDS(file.path(root, "data_small", "rogue_res_list.rds"))
mat <- as.matrix(rl$Synovium_TNK[["0.5"]])
df <- as.data.table(as.table(mat))
setnames(df, c("dataset", "cluster", "rogue"))
df <- df[is.finite(rogue)]
cl_ord <- as.character(sort(as.integer(unique(df$cluster))))
df[, cluster := factor(as.character(cluster), levels = cl_ord)]

p <- ggplot(df, aes(x = cluster, y = rogue)) +
  geom_boxplot(width = 0.54, outlier.shape = NA, fill = "white", colour = "#4669A8", linewidth = 0.55) +
  geom_jitter(width = 0.14, size = 1.6, alpha = 0.72, colour = "#5B88BD") +
  scale_y_continuous(breaks = pretty_breaks(n = 4)) +
  labs(title = "Integrated synovial T/NK cells", x = "Clusters", y = "ROGUE") +
  theme_jtm_box(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.title = element_text(size = 8.2, face = "bold"),
    axis.text  = element_text(size = 7.6, face = "bold"),
    plot.margin = margin(8, 8, 6, 8)
  )

save_panel_pdf_png(p, "sfig03", "G", width_in = 4.35, height_in = 2.75)
