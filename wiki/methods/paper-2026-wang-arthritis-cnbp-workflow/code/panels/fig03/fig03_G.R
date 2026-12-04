#!/usr/bin/env Rscript
# Fig 3G (Plan A Full Backfill): Top 8-cluster TF Scale activity line profile (incl. MYC, KLF16, ZNF513 from extended VIPER)
# + Bottom TRUE SIGNED Spearman correlation heatmap against EXACT ORIGINAL 2 PATHWAYS:
#   1) Regulation of acute inflammatory response (GOBP_ACUTE_INFLAMM)
#   2) T cell differentiation involved in immune response (GOBP_T_CELL_DIFF)
# ZERO clamping of negative correlations! Preserves exact signed rho in [-1, +1] with bidirectional colorbar.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
dv  <- readRDS(file.path(root, "data_small", "dorothea_viper_nes.rds"))
ext <- fread(file.path(root, "data_small", "s9_tf_extended_viper.tsv"))
bf  <- fread(file.path(root, "data_small", "s8_syn_mye_gobp_backfill.tsv.gz"),
             select = c("subcluster", "GOBP_ACUTE_INFLAMM", "GOBP_T_CELL_DIFF"))

# Merge core DoRothEA A-C Synovium TF means + extended DoRothEA A-E TFs (adds KLF16, ZNF513, BCL11B, IKZF3, etc.)
syn_tf_core <- dv$Synovium_Myeloid$tf_cluster_means[, SYN_MYE_LEVELS, drop = FALSE]
ext_syn <- ext[compartment == "Synovium_Myeloid" & subcluster %in% SYN_MYE_LEVELS]
ext_wide <- dcast(ext_syn, tf ~ subcluster, value.var = "mean_nes")
ext_mat <- as.matrix(ext_wide[, ..SYN_MYE_LEVELS])
rownames(ext_mat) <- ext_wide$tf
add_tfs <- setdiff(rownames(ext_mat), rownames(syn_tf_core))
syn_tf <- rbind(syn_tf_core, ext_mat[add_tfs, SYN_MYE_LEVELS, drop = FALSE])
rm(dv, ext, ext_syn, ext_wide, ext_mat); invisible(gc(FALSE))

pw_means <- bf[subcluster %in% SYN_MYE_LEVELS, .(
  acute = mean(GOBP_ACUTE_INFLAMM, na.rm = TRUE),
  tcell = mean(GOBP_T_CELL_DIFF, na.rm = TRUE)
), by = subcluster]
setkey(pw_means, subcluster)
pw_means <- pw_means[SYN_MYE_LEVELS]
rm(bf); invisible(gc(FALSE))

# Exact SIGNED Spearman correlations across the 8 subclusters (NO truncation or zero clamping!)
cor_acute <- apply(syn_tf, 1, function(x) suppressWarnings(cor(x, pw_means$acute, method = "spearman")))
cor_tcell <- apply(syn_tf, 1, function(x) suppressWarnings(cor(x, pw_means$tcell, method = "spearman")))

anchor_tfs <- intersect(
  c("MYC", "KLF16", "ZNF513", "HIF1A", "STAT2", "CREB1", "SPIB", "NFYB", "RELB", "RARA", "BATF2", "ATF5", "HES6", "TCF23"),
  rownames(syn_tf)
)
ranked_tfs <- names(sort(abs(cor_acute) + abs(cor_tcell), decreasing = TRUE))
sel_tfs <- unique(c(anchor_tfs, ranked_tfs))[1:26]
sel_tfs <- sel_tfs[order(cor_tcell[sel_tfs] + cor_acute[sel_tfs], decreasing = TRUE)]

sub_m <- syn_tf[sel_tfs, SYN_MYE_LEVELS, drop = FALSE]
sub_z <- t(apply(sub_m, 1, function(v) {
  s <- sd(v, na.rm = TRUE)
  if (!is.finite(s) || s == 0) rep(0, length(v)) else (v - mean(v, na.rm = TRUE)) / s
}))
colnames(sub_z) <- SYN_MYE_LEVELS

df_line <- expand.grid(TF = sel_tfs, subcluster = SYN_MYE_LEVELS, stringsAsFactors = FALSE)
df_line$val <- as.vector(sub_z)
df_line$TF  <- factor(df_line$TF, levels = sel_tfs)
df_line$subcluster <- factor(df_line$subcluster, levels = SYN_MYE_LEVELS)

lbl_cl <- make_sup_expr_vec(SYN_MYE_SHORT[SYN_MYE_LEVELS], bold_face = TRUE)
names(lbl_cl) <- SYN_MYE_LEVELS

p_top <- ggplot(df_line, aes(x = TF, y = val, colour = subcluster, group = subcluster)) +
  geom_line(linewidth = 0.48, alpha = 0.92) +
  geom_point(size = 1.05) +
  scale_colour_manual(values = PAL_SYN_MYE, labels = lbl_cl, name = NULL) +
  guides(colour = guide_legend(ncol = 1, override.aes = list(size = 2.4, linewidth = 0.6))) +
  scale_y_continuous(labels = fmt_minus, breaks = c(-2, -1, 0, 1, 2)) +
  labs(x = NULL, y = "Scale activity") +
  theme_jtm_box(base_size = 9.0) +
  theme(
    axis.text.x = element_blank(),
    axis.ticks.x = element_blank(),
    legend.position = "right",
    legend.key.height = unit(3.3, "mm"),
    legend.text = element_text(size = 7.8, face = "bold"),
    legend.margin = margin(0, 2, 0, 4),
    plot.margin = margin(6, 4, 2, 10)
  )

pw_names <- c("T cell differentiation involved\nin immune response",
              "Regulation of acute inflammatory\nresponse")
df_hm <- rbind(
  data.frame(TF = sel_tfs, pathway = pw_names[2], rho = as.numeric(cor_acute[sel_tfs]), stringsAsFactors = FALSE),
  data.frame(TF = sel_tfs, pathway = pw_names[1], rho = as.numeric(cor_tcell[sel_tfs]), stringsAsFactors = FALSE)
)
df_hm$TF      <- factor(df_hm$TF, levels = sel_tfs)
df_hm$pathway <- factor(df_hm$pathway, levels = pw_names)

p_bot <- ggplot(df_hm, aes(x = TF, y = pathway, fill = rho)) +
  geom_tile(colour = "white", linewidth = 0.40) +
  scale_fill_gradient2(
    low = "#C85A4B", mid = "#F7F7F7", high = "#2E69A8", midpoint = 0,
    limits = c(-1, 1),
    breaks = c(-1, -0.5, 0, 0.5, 1),
    labels = fmt_minus(c("-1.0", "-0.5", "0.0", "0.5", "1.0")),
    name = "Spearman \u03c1",
    guide = guide_colorbar(
      direction = "horizontal",
      title.position = "top",
      barwidth = unit(25, "mm"),
      barheight = unit(2.2, "mm"),
      ticks.colour = "#111111",
      frame.colour = "#222222",
      frame.linewidth = 0.40
    )
  ) +
  scale_y_discrete(position = "right") +
  labs(x = NULL, y = NULL) +
  theme_jtm_open(base_size = 9.0) +
  theme(
    axis.line = element_blank(),
    axis.ticks.y = element_blank(),
    axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 7.6, face = "bold"),
    axis.text.y = element_text(size = 7.5, face = "bold", hjust = 0, lineheight = 0.86),
    legend.position = "right",
    legend.title = element_text(size = 7.8, face = "bold"),
    legend.text  = element_text(size = 7.2, face = "bold"),
    plot.margin = margin(1, 4, 4, 10)
  )

p_all <- (p_top / p_bot) + plot_layout(heights = c(0.68, 0.32))

save_panel_pdf_png(p_all, "fig03", "G", width_in = 9.20, height_in = 3.65)
