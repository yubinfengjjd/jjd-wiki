#!/usr/bin/env Rscript
# Fig 2F (Plan A Full Backfill): External-unavailable verified age metadata minimalist placeholder
# Verified by runs/gse211783_age_audit_receipt.json (verdict = external_unavailable_verified).
# Follows 2026-12-03 two-tier gap policy: removes heavy grey diagnostic box; uses clean light hairline placeholder.
fa <- grep("^--file=", commandArgs(FALSE), value = TRUE)
this_dir <- if (length(fa) > 0L) dirname(normalizePath(sub("^--file=", "", fa[1]), winslash = "/")) else getwd()
source(file.path(dirname(dirname(this_dir)), "figures", "theme_tokens.R"))
suppressPackageStartupMessages(library(jsonlite))

root <- resolve_paper_root()
rcpt <- jsonlite::fromJSON(file.path(root, "runs", "gse211783_age_audit_receipt.json"))
stopifnot(identical(rcpt$verdict, "external_unavailable_verified"))
stopifnot(isFALSE(rcpt$moesm2_table_s1_has_age_column))

p <- ggplot() +
  annotate("rect", xmin = 0.04, xmax = 0.96, ymin = 0.08, ymax = 0.92,
           fill = "#FCFCFC", colour = "#DCDCDC", linewidth = 0.45, linetype = "dashed") +
  annotate("text", x = 0.50, y = 0.56,
           label = expression(bold("CXCR2"^"+"*" monocyte age-stratified Log2(R o/e)")),
           family = JTM_FONT, size = 3.05, colour = "#222222") +
  annotate("text", x = 0.50, y = 0.39,
           label = "Age metadata unavailable in public GEO/Table S1",
           family = JTM_FONT, fontface = "italic", size = 2.70, colour = "#666666") +
  scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) +
  scale_y_continuous(limits = c(0, 1), expand = c(0, 0)) +
  labs(x = NULL, y = NULL) +
  theme_void(base_family = JTM_FONT) +
  theme(
    plot.background = element_rect(fill = "white", colour = NA),
    plot.margin = margin(10, 6, 8, 12)
  )

save_panel_pdf_png(p, "fig02", "F", width_in = 2.90, height_in = 2.02)
