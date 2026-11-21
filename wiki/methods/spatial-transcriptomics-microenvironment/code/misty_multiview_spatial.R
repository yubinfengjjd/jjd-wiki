# Native mistyR multi-view spatial dependency modeling (Intraview + Gaussian Paraview).
# Adapted from Li et al., JTM 2026 (PMC13508459, Fig 3A/E & Fig S4).

run_misty_multiview <- function(prop_df, coords_df, paraview_scale = 2.0, cv_folds = 5L, seed = 42L) {
  if (!requireNamespace("mistyR", quietly = TRUE)) stop("Missing required R package: mistyR")
  dmat <- as.matrix(stats::dist(coords_df[, c("x", "y")]))
  diag(dmat) <- Inf
  nn1 <- apply(dmat, 1, min)
  l_rad <- (mean(nn1) + stats::sd(nn1)) * paraview_scale
  tmp_dir <- tempfile("misty_run_")
  on.exit(unlink(tmp_dir, recursive = TRUE), add = TRUE)
  views <- mistyR::add_paraview(mistyR::create_initial_view(prop_df), coords_df[, c("x", "y")], l = l_rad, family = "gaussian")
  suppressMessages(mistyR::run_misty(views, results.folder = tmp_dir, bypass.intra = FALSE, cv.folds = as.integer(cv_folds), seed = as.integer(seed), verbose = FALSE))
  res <- suppressMessages(mistyR::collect_results(tmp_dir))
  list(importances = as.data.frame(res$importances), improvements = as.data.frame(res$improvements))
}
