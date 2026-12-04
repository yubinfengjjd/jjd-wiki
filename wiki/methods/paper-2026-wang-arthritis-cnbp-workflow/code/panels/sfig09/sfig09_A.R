#!/usr/bin/env Rscript
# SFig 9A: Age + gender adjusted multivariable linear regression forest plot for GSE225731
# Directly binds frozen data_small/s12_lm_forest.tsv (ZERO inline statistical tests!).
# E-MTAB-11611 (S9B) and E-MTAB-6141 (S9C) are RAW FASTQ-only excluded per Gate 1 Option B.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages({
  library(data.table)
})

root <- resolve_paper_root()
df <- fread(file.path(root, "data_small", "s12_lm_forest.tsv"))
df <- df[dataset == "GSE225731"]

# Order bottom-to-top matching Original SFig 9A (DAS28CRP, TJC28, SJC28, VASM)
ep_ord <- c("DAS28CRP", "TJC28", "SJC28", "VASM")
df <- df[endpoint %in% ep_ord]
df[, endpoint := factor(endpoint, levels = ep_ord)]
setorder(df, endpoint)
df[, y_idx := as.numeric(endpoint)]

fmt_pfdr_expr <- function(p, fdr) {
  fp <- function(v) {
    if (!is.finite(v)) return("NA")
    if (v < 0.001) gsub("e\\-0", "e\u2212", sprintf("%.2e", v))
    else if (v < 0.01) sprintf("%.4f", v)
    else sprintf("%.3f", v)
  }
  sprintf("italic(P) == '%s' * ',' ~ italic(FDR) == '%s'", fp(p), fp(fdr))
}
df[, lbl_expr := mapply(fmt_pfdr_expr, p_value, fdr_bh)]

# Position P/FDR labels cleanly ABOVE each row's CI whisker and strictly RIGHT of x=0 (0 overlap with dashed line/bars)
df[, lbl_x := 8]
df[endpoint == "DAS28CRP", lbl_x := 6]
df[endpoint == "TJC28",    lbl_x := 10]
df[endpoint == "SJC28",    lbl_x := 10]
df[endpoint == "VASM",     lbl_x := 10]

x_lo <- min(df$conf_low, -10, na.rm = TRUE) - 8
x_hi <- max(df$conf_high, 80, na.rm = TRUE) + 14

p <- ggplot(df, aes(x = beta, y = y_idx)) +
  geom_vline(xintercept = 0, linetype = "dashed", colour = "#444444", linewidth = 0.65) +
  geom_errorbarh(aes(xmin = conf_low, xmax = conf_high), height = 0.16, colour = "#111111", linewidth = 0.68) +
  geom_point(size = 3.0, colour = "#111111", fill = "#111111", shape = 16) +
  geom_text(
    aes(x = lbl_x, y = y_idx + 0.34, label = lbl_expr),
    parse = TRUE, family = JTM_FONT, size = 3.0, colour = "#111111", hjust = 0
  ) +
  scale_y_continuous(
    breaks = seq_along(ep_ord),
    labels = ep_ord,
    limits = c(0.55, 4.72),
    expand = c(0, 0)
  ) +
  scale_x_continuous(
    limits = c(x_lo, x_hi),
    breaks = pretty_breaks(n = 6),
    labels = function(x) gsub("-", "\u2212", as.character(x))
  ) +
  labs(
    title = "GSE225731 (adjusted for age + gender)",
    x = expression(bold("Effect of CNBP"^"+" * " macrophage signatures (beta, 95% CI)")),
    y = NULL
  ) +
  theme_jtm_open(base_size = 9.5) +
  theme(
    plot.title = element_text(size = 10.6, face = "bold", hjust = 0.5, margin = margin(b = 6)),
    axis.text.y = element_text(size = 9.4, face = "bold", colour = "#111111"),
    axis.text.x = element_text(size = 8.8, face = "bold", colour = "#111111"),
    axis.title.x = element_text(size = 9.6, face = "bold", colour = "#111111", margin = margin(t = 5)),
    plot.margin = margin(8, 12, 8, 8)
  )

save_panel_pdf_png(p, "sfig09", "A", width_in = 6.86, height_in = 3.82)
