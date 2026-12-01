# Atomic Panel Script: Fig 2C — 3-block Fib Cox + 5-Subtype Ro/e + 3-Tissue Ro/e composite heatmap
# Native pkg: ComplexHeatmap (L1); PH-violated C3/C8/C12 shown grey hatched (no constant HR)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

draw_2c <- function() {
  draw_cox_roe_composite(
    lineage_key   = "Fib",
    col_order     = FIB_PAPER_ORDER,
    roe_sub_file  = file.path(PAPER_ROOT, "data_small", "tables", "caf_roe_subtype.tsv"),
    roe_tis_file  = file.path(PAPER_ROOT, "data_small", "tables", "caf_roe_tissue.tsv"),
    inhouse_file  = file.path(PAPER_ROOT, "data_small", "tables", "moesm5_inhouse_cox_official.tsv"),
    tcga_cox_file = file.path(PAPER_ROOT, "data_small", "tables", "tcga_brca_multivar_cox_36clusters.tsv"),
    cell_fs = 7.2, label_fs = 8.0
  )
}

save_panel_outputs(draw_fn = draw_2c, fig_id = "fig02", panel_id = "C", width_in = 5.02, height_in = 3.85)
cat("[DONE] fig02_C\n")
