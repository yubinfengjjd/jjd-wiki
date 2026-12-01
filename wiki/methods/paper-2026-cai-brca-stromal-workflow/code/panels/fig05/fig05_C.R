# Atomic Panel Script: Fig 5C — 3-block Mural Cox + 5-Subtype Ro/e + 3-Tissue Ro/e composite heatmap
# Native pkg: ComplexHeatmap (L1)

source(file.path(
  Sys.getenv("PAPER_ROOT", dirname(dirname(dirname(dirname(normalizePath(
    sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
    winslash = "/"
  )))))),
  "src", "figures", "theme_tokens.R"
))

draw_5c <- function() {
  draw_cox_roe_composite(
    lineage_key   = "Mural",
    col_order     = MURAL_FIG5C_ORDER,
    roe_sub_file  = file.path(PAPER_ROOT, "data_small", "tables", "pvl_roe_subtype.tsv"),
    roe_tis_file  = file.path(PAPER_ROOT, "data_small", "tables", "pvl_roe_tissue.tsv"),
    inhouse_file  = file.path(PAPER_ROOT, "data_small", "tables", "moesm5_inhouse_cox_official.tsv"),
    tcga_cox_file = file.path(PAPER_ROOT, "data_small", "tables", "tcga_brca_multivar_cox_36clusters.tsv"),
    cell_fs = 7.4, label_fs = 8.0
  )
}

save_panel_outputs(draw_fn = draw_5c, fig_id = "fig05", panel_id = "C", width_in = 4.12, height_in = 3.78)
cat("[DONE] fig05_C\n")
