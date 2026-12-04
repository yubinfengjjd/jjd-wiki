#!/usr/bin/env Rscript
# Fig 7G: CD56+CD16- NK (SynTNK_4) Log2(Ro/e) lollipop across RA, PsA, OA, AS from roe_tables.rds$Synovium_TNK
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
roe_obj <- readRDS(file.path(root, "data_small", "roe_tables.rds"))$Synovium_TNK
roe_mat <- roe_obj$roe
obs_mat <- roe_obj$observed

dis_ord <- c("RA", "PsA", "OA", "AS")
nk_col  <- "SynTNK_4"

tot_all <- sum(obs_mat)
tot_nk  <- sum(obs_mat[, nk_col])

rows <- lapply(dis_ord, function(d) {
  r_val <- as.numeric(roe_mat[d, nk_col])
  obs_d_nk <- obs_mat[d, nk_col]
  obs_d_ot <- sum(obs_mat[d, ]) - obs_d_nk
  obs_o_nk <- tot_nk - obs_d_nk
  obs_o_ot <- (tot_all - sum(obs_mat[d, ])) - obs_o_nk
  ct_mat <- matrix(c(obs_d_nk, obs_d_ot, obs_o_nk, obs_o_ot), nrow = 2, byrow = TRUE)
  pval <- suppressWarnings(chisq.test(ct_mat, correct = FALSE)$p.value)
  data.table(
    disease = d,
    roe = r_val,
    log2_roe = log2(pmax(r_val, 1e-4)),
    pval = pval
  )
})
df <- rbindlist(rows)
df[, disease := factor(disease, levels = dis_ord)]
df[, p_lbl := vapply(pval, fmt_p_expr, character(1))]

pal_dis <- c("RA" = "#5D9E6C", "PsA" = "#B6CE82", "OA" = "#6F8EC0", "AS" = "#F0B9B3")
yr <- range(c(0, df$log2_roe))
yspan <- max(diff(yr), 0.5)
df[, y_txt := ifelse(log2_roe >= 0, log2_roe + 0.14 * yspan, log2_roe - 0.14 * yspan)]

p <- ggplot(df, aes(x = disease, y = log2_roe, colour = disease)) +
  geom_hline(yintercept = 0, linetype = "dashed", colour = "#666666", linewidth = 0.45) +
  geom_segment(aes(xend = disease, y = 0, yend = log2_roe), linewidth = 0.70) +
  geom_point(size = 4.2) +
  geom_text(aes(y = y_txt, label = p_lbl), parse = TRUE,
            family = JTM_FONT, size = 2.25, colour = "#111111", show.legend = FALSE) +
  scale_colour_manual(values = pal_dis, guide = "none") +
  scale_y_continuous(limits = c(yr[1] - 0.30 * yspan, yr[2] + 0.30 * yspan),
                     labels = fmt_minus, breaks = pretty_breaks(n = 4)) +
  labs(title = expression(bold("NK log"[2]*"(R"[o/e]*")")), x = NULL, y = NULL) +
  theme_jtm_open(base_size = 8.4) +
  theme(
    plot.title = element_text(size = 8.8, face = "bold", hjust = 0.5, margin = margin(b = 2)),
    axis.text.x = element_text(size = 7.8, face = "bold", angle = 35, hjust = 1),
    axis.text.y = element_text(size = 7.6, face = "bold"),
    plot.margin = margin(10, 6, 6, 8)
  )

save_panel_pdf_png(p, "fig07", "G", width_in = 2.25, height_in = 3.25)
