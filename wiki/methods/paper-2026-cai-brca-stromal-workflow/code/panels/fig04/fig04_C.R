# Atomic Panel Script: Fig 4C — 3-block EC Cox + 5-Subtype Ro/e + 3-Tissue Ro/e composite heatmap
# Native pkg: ComplexHeatmap (L1)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

draw_4c <- function() {
  draw_cox_roe_composite(
    lineage_key   = "EC",
    col_order     = EC_PAPER_ORDER,
    roe_sub_file  = file.path(PAPER_ROOT, "data_small", "tables", "endo_roe_subtype.tsv"),
    roe_tis_file  = file.path(PAPER_ROOT, "data_small", "tables", "endo_roe_tissue.tsv"),
    inhouse_file  = file.path(PAPER_ROOT, "data_small", "tables", "moesm5_inhouse_cox_official.tsv"),
    tcga_cox_file = file.path(PAPER_ROOT, "data_small", "tables", "tcga_brca_multivar_cox_36clusters.tsv"),
    cell_fs = 7.3, label_fs = 8.0
  )
}

save_panel_outputs(draw_fn = draw_4c, fig_id = "fig04", panel_id = "C", width_in = 4.36, height_in = 3.80)
cat("[DONE] fig04_C\n")
