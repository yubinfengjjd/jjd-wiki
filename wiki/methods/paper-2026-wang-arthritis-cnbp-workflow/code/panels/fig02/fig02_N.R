#!/usr/bin/env Rscript
# Fig 2N (Plan A Full Backfill): Multi-series profile line plot of ALL 6 EXACT ORIGINAL PAPER TFs
# (BCL11B, IKZF3, MYBL1, PITX2, TBX21, TCF7L2) across all 12 PB myeloid subclusters!
# Merges data_small/s9_tf_extended_viper.tsv (DoRothEA A-E) + data_small/dorothea_viper_nes.rds (DoRothEA A-C).
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
ext <- fread(file.path(root, "data_small", "s9_tf_extended_viper.tsv"))
dv  <- readRDS(file.path(root, "data_small", "dorothea_viper_nes.rds"))
tf_mat_core <- dv$PB_Myeloid$tf_cluster_means

# Exact x-axis order matching Original Fig 2N
orig6_tfs <- c("BCL11B", "IKZF3", "MYBL1", "PITX2", "TBX21", "TCF7L2")

# Build unified cluster-mean table for all 6 TFs x 12 PBMye subclusters
ext_pb <- ext[compartment == "PB_Myeloid" & tf %in% orig6_tfs & subcluster %in% PB_MYE_LEVELS,
              .(TF = tf, subcluster = subcluster, val = mean_nes)]
core_tfs <- setdiff(orig6_tfs, unique(ext_pb$TF))
stopifnot(all(core_tfs %in% rownames(tf_mat_core)))
core_m <- tf_mat_core[core_tfs, PB_MYE_LEVELS, drop = FALSE]
core_dt <- data.table(
  TF = rep(rownames(core_m), times = ncol(core_m)),
  subcluster = rep(colnames(core_m), each = nrow(core_m)),
  val = as.vector(core_m)
)
df <- rbind(ext_pb, core_dt)
stopifnot(nrow(df) == length(orig6_tfs) * length(PB_MYE_LEVELS))
df[, TF := factor(TF, levels = orig6_tfs)]
df[, subcluster := factor(subcluster, levels = PB_MYE_LEVELS)]

p_main <- ggplot(df, aes(x = TF, y = val, colour = subcluster, group = subcluster)) +
  geom_line(linewidth = 0.85, alpha = 0.90) +
  geom_point(size = 2.4) +
  scale_colour_manual(values = PAL_PB_MYE, guide = "none") +
  scale_y_continuous(labels = fmt_minus, breaks = pretty_breaks(n = 4)) +
  labs(x = NULL, y = "Mean regulon") +
  theme_jtm_box(base_size = 10.5) +
  theme(
    axis.title.y = element_text(size = 10.5, face = "bold"),
    axis.text.x = element_text(size = 9.0, face = "bold"),
    axis.text.y = element_text(size = 9.0, face = "bold"),
    plot.margin = margin(10, 8, 2, 14)
  )

leg_df <- data.frame(
  x = seq_along(PB_MYE_LEVELS),
  subcluster = factor(PB_MYE_LEVELS, levels = PB_MYE_LEVELS),
  lbl = PB_MYE_SHORT[PB_MYE_LEVELS],
  stringsAsFactors = FALSE
)
lbl_expr <- make_sup_expr_vec(leg_df$lbl, bold_face = TRUE)

p_leg <- ggplot(leg_df, aes(x = x, y = 1, colour = subcluster)) +
  geom_point(size = 3.4) +
  scale_colour_manual(values = PAL_PB_MYE, guide = "none") +
  scale_x_continuous(breaks = leg_df$x, labels = lbl_expr, limits = c(0.4, nrow(leg_df) + 0.6), expand = c(0, 0)) +
  scale_y_continuous(limits = c(0.75, 1.25)) +
  theme_void(base_family = JTM_FONT) +
  theme(
    axis.text.x = element_text(family = JTM_FONT, face = "bold", size = 8.2, colour = "#111111",
                               angle = 45, hjust = 1, vjust = 1, margin = margin(t = -1)),
    plot.margin = margin(0, 8, 2, 24)
  )

p_all <- (p_main / p_leg) + plot_layout(heights = c(0.60, 0.40))

save_panel_pdf_png(p_all, "fig02", "N", width_in = 4.10, height_in = 3.30)
