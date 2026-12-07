# src/panels/fig03/fig03_A.R — GMM 9-cluster scatter across 65,535 LR models + cluster ellipses
args <- commandArgs(trailingOnly = FALSE)
f_arg <- grep("^--file=", args, value = TRUE)
p_root <- if (length(f_arg) > 0) normalizePath(file.path(dirname(sub("^--file=", "", f_arg[1])), "../../.."), winslash = "/") else getwd()
Sys.setenv(PAPER_ROOT = p_root)
source(file.path(p_root, "src", "theme_tokens.R"))

df <- read.delim(file.path(PAPER_ROOT, "data_small", "fig03_gmm_65535_models.tsv"), check.names = FALSE)
df$gmm_cluster <- factor(df$gmm_cluster, levels = paste0("C", 1:9))
# Deterministic ordering by (n_genes, model_idx) across 1:65535 matching original diagonal sweep
ord <- order(df$n_genes, df$model_idx)
df$x_pos <- integer(nrow(df))
df$x_pos[ord] <- seq_len(nrow(df))

# Compute exact cluster centroids & 1.5-SD axis-aligned / covariance ellipses on full 65,535 models
ell_list <- list()
cent_list <- list()
theta <- seq(0, 2 * pi, length.out = 100)
for (cl in levels(df$gmm_cluster)) {
  sub <- df[df$gmm_cluster == cl, c("x_pos", "auc_apparent")]
  mu <- colMeans(sub)
  cv <- stats::cov(sub)
  eig <- eigen(cv)
  axes <- sqrt(pmax(eig$values, 0)) * 1.45
  rot <- eig$vectors %*% rbind(axes[1] * cos(theta), axes[2] * sin(theta))
  ell_list[[cl]] <- data.frame(
    x = mu[1] + rot[1, ],
    y = mu[2] + rot[2, ],
    gmm_cluster = cl
  )
  cent_list[[cl]] <- data.frame(x = mu[1], y = mu[2], gmm_cluster = cl)
}
ell_df  <- do.call(rbind, ell_list)
cent_df <- do.call(rbind, cent_list)

# Stratified deterministic thinning (~7,200 points + all cluster extrema) to keep crisp fast vector PDF
set.seed(42)
keep_idx <- unlist(lapply(split(seq_len(nrow(df)), df$gmm_cluster), function(ix) {
  k <- min(length(ix), 800L)
  ext <- c(ix[which.min(df$auc_apparent[ix])], ix[which.max(df$auc_apparent[ix])],
           ix[which.min(df$x_pos[ix])], ix[which.max(df$x_pos[ix])])
  unique(c(ext, sample(ix, k)))
}))
df_plot <- df[keep_idx, , drop = FALSE]

p <- ggplot(df_plot, aes(x = x_pos, y = auc_apparent, colour = gmm_cluster, shape = gmm_cluster)) +
  geom_point(size = 1.05, alpha = 0.85, stroke = 0.38) +
  geom_path(data = ell_df, aes(x = x, y = y, group = gmm_cluster),
            inherit.aes = FALSE, colour = "#333333", linewidth = 0.52, alpha = 0.85) +
  geom_point(data = cent_df, aes(x = x, y = y),
             inherit.aes = FALSE, shape = 8, size = 1.8, colour = "#222222", stroke = 0.55) +
  scale_colour_manual(values = PAL_GMM9, name = NULL) +
  scale_shape_manual(values = SHAPE_GMM9, name = NULL) +
  scale_x_continuous(breaks = c(0, 20000, 40000, 60000), labels = c("0", "20000", "40000", "60000")) +
  scale_y_continuous(breaks = seq(0.5, 0.9, by = 0.1), labels = sprintf("%.1f", seq(0.5, 0.9, by = 0.1))) +
  coord_cartesian(xlim = c(-1500, 67000), ylim = c(0.47, 0.925)) +
  guides(colour = guide_legend(ncol = 3, override.aes = list(size = 2.0, alpha = 1)),
         shape  = guide_legend(ncol = 3)) +
  labs(
    title = "Gaussian Mixture Models",
    x = "Sorted models (1:65535)",
    y = "AUC of training models"
  ) +
  theme_sun_box() +
  theme(
    legend.position = c(0.70, 0.17),
    legend.background = element_rect(fill = alpha("white", 0.95), colour = INK_BLACK, linewidth = 0.45),
    legend.margin = margin(2, 4, 2, 4),
    legend.key.height = unit(9.5, "pt"),
    legend.key.width  = unit(9.5, "pt"),
    legend.text = element_text(size = 8.2, colour = INK_BLACK),
    plot.title = element_text(size = 10.8, hjust = 0.5)
  )

save_panel_pdf_png(p, file.path(PAPER_ROOT, "runs", "panels", "fig03", "fig03_A.pdf"), 3.55, 3.70)
