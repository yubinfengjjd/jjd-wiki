#!/usr/bin/env Rscript
# SFig 4B: 2x4 grid of 7 held-out PB Myeloid LODO Precision-Recall curves (Log2FC >= 0.2) + prevalence baselines
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
  library(patchwork)
})

root <- resolve_paper_root()
ld <- readRDS(file.path(root, "data_small", "lodo_roc_pr.rds"))
met <- fread(file.path(root, "data_small", "s6_lodo_metrics.tsv"))[compartment == "PB_Myeloid" & log2fc_thr == 0.2]

ds_ord <- c("E-MTAB-10948", "E-MTAB-8207", "GSE159117", "GSE205095", "GSE207633", "GSE211783", "GSE216883")

make_pr <- function(ds_name) {
  key <- paste0("PB_Myeloid_", ds_name, "_lfc0.2")
  obj <- ld[[key]]
  pr  <- as.data.table(obj$pr_df)
  row_m <- met[heldout_dataset == ds_name][1]
  auprc <- if (!is.null(row_m$auprc_tiesafe) && is.finite(row_m$auprc_tiesafe)) row_m$auprc_tiesafe else as.numeric(obj$auprc)
  prev  <- if (!is.null(row_m$pos_prevalence_baseline) && is.finite(row_m$pos_prevalence_baseline)) row_m$pos_prevalence_baseline else as.numeric(obj$prevalence)

  # Downsample dense PR curves cleanly while keeping endpoints
  if (nrow(pr) > 800L) {
    idx <- unique(round(seq(1, nrow(pr), length.out = 800L)))
    pr <- pr[idx]
  }
  ymax <- max(pr$precision, prev * 2.5, 0.08, na.rm = TRUE)
  y_txt <- ymax * 0.94

  ggplot(pr, aes(x = recall, y = precision)) +
    geom_hline(yintercept = prev, linetype = "dashed", colour = "#666666", linewidth = 0.45) +
    geom_line(colour = "#222222", linewidth = 0.60) +
    annotate("text", x = 0.98, y = y_txt, label = sprintf("Prevalence = %.4f", prev),
             hjust = 1, vjust = 1, family = JTM_FONT, fontface = "bold", size = 2.35, colour = "#111111") +
    scale_x_continuous(limits = c(0, 1), breaks = c(0, 0.25, 0.50, 0.75, 1.00),
                       labels = c("0.00", "0.25", "0.50", "0.75", "1.00")) +
    scale_y_continuous(limits = c(0, ymax * 1.05), breaks = pretty_breaks(n = 4)) +
    labs(title = sprintf("%s\nAUPRC = %.3f", ds_name, auprc), x = "Recall", y = "Precision") +
    theme_jtm_open(base_size = 8.0) +
    theme(
      plot.title = element_text(size = 8.0, face = "bold", hjust = 0, lineheight = 0.95, margin = margin(b = 2)),
      axis.title = element_text(size = 7.8, face = "bold"),
      axis.text  = element_text(size = 7.0, face = "bold"),
      plot.margin = margin(6, 7, 4, 6)
    )
}

plist <- lapply(ds_ord, make_pr)
plist[[8]] <- ggplot() + theme_void()
p_all <- wrap_plots(plist, ncol = 4, nrow = 2) &
  theme(plot.background = element_rect(fill = "white", colour = NA))

save_panel_pdf_png(p_all, "sfig04", "B", width_in = 10.55, height_in = 5.40)
