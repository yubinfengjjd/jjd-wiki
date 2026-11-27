#!/usr/bin/env Rscript
# ==============================================================================
# pmc13788201 — Fig. 2 Panel E (Atomic Panel Script)
# MP8 Hallmark Enrichment Dual X-Axis (-log10 p-value bars + Rich Factor line)
# Physical Size : 3.45 x 2.45 in (exact 1:1 vector PDF + 300-DPI PNG)
# ==============================================================================

.this_script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])
.src_root <- if (!is.na(.this_script) && nzchar(.this_script)) {
  dirname(dirname(dirname(normalizePath(.this_script))))
} else {
  "src"
}
source(file.path(.src_root, "figures", "theme_tokens.R"))

suppressPackageStartupMessages({
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(scales)
  library(grid)
})

enr <- data.table::fread(file.path(DATA_DIR, "fig02", "fig02_mp8_enrichment.tsv"), data.table = FALSE)
stopifnot(nrow(enr) >= 5, all(is.finite(enr$neglog10_pvalue)), all(is.finite(enr$rich_factor)))

enr_top <- enr %>%
  dplyr::arrange(dplyr::desc(neglog10_pvalue)) %>%
  head(10) %>%
  dplyr::mutate(
    clean_name = gsub("^HALLMARK_", "", Description),
    clean_name = gsub("_", " ", clean_name, fixed = TRUE),
    clean_name = tools::toTitleCase(tolower(clean_name)),
    clean_name = gsub("Uv Response Dn", "UV Response (DN)", clean_name, fixed = TRUE),
    clean_name = gsub("Tnfa Signaling via Nfkb", paste0("TNF", intToUtf8(0x03B1L), " Signaling via NF-", intToUtf8(0x03BAL), "B"), clean_name, fixed = TRUE),
    clean_name = gsub("P53", "P53", clean_name, fixed = TRUE),
    clean_name = factor(clean_name, levels = rev(clean_name))
  )

max_nl <- max(enr_top$neglog10_pvalue, na.rm = TRUE)
max_rf <- max(enr_top$rich_factor, na.rm = TRUE)
scale_rf <- max_nl / max(max_rf, 0.01)

p_E <- ggplot2::ggplot(enr_top, ggplot2::aes(y = clean_name)) +
  ggplot2::geom_col(ggplot2::aes(x = neglog10_pvalue), fill = "#92B9DA", colour = "#5A89B4", linewidth = 0.25, width = 0.60) +
  ggplot2::geom_path(ggplot2::aes(x = rich_factor * scale_rf, group = 1), colour = "#1F4E85", linewidth = 0.65) +
  ggplot2::geom_point(ggplot2::aes(x = rich_factor * scale_rf), shape = 21, fill = "#1F4E85", colour = "white", stroke = 0.35, size = 2.0) +
  ggplot2::scale_x_continuous(
    name = paste0(intToUtf8(0x2212L), "log10(pvalue)"),
    expand = ggplot2::expansion(mult = c(0.01, 0.08)),
    sec.axis = ggplot2::sec_axis(~ . / scale_rf, name = "Rich Factor", labels = scales::number_format(accuracy = 0.05))
  ) +
  ggplot2::labs(y = NULL) +
  theme_npj_panel(base_size = 7.4, framed = TRUE) +
  ggplot2::theme(
    panel.border     = ggplot2::element_rect(fill = NA, colour = TOKEN_BORDER_BLACK, linewidth = 0.75),
    axis.text.y      = ggplot2::element_text(size = 6.2, face = "italic", colour = TOKEN_INK_PRIMARY),
    axis.text.x      = ggplot2::element_text(size = 6.4),
    axis.title.x     = ggplot2::element_text(size = 7.2),
    axis.title.x.top = ggplot2::element_text(size = 7.2, colour = "#1F4E85", face = "bold"),
    plot.margin      = ggplot2::margin(8, 6, 4, 2)
  )

export_panel_ggplot(p_E, "fig02", "E", width_in = 3.45, height_in = 2.45, dpi = 300L)
rm(list = ls()); gc()
