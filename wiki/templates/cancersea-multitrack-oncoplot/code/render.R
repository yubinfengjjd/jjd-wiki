suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
  library(dplyr)
  library(readr)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
tpl_root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1]))))
data_dir <- get_arg("--data")
out_dir  <- get_arg("--out")
style_file <- get_arg("--style", NULL)
if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec <- jsonlite::fromJSON(file.path(tpl_root, "spec.json"), simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && file.exists(style_file)) {
  override <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  for (k in names(override)) if (!is.null(override[[k]])) style[[k]] <- override[[k]]
}
w_in <- if (!is.null(style$width_in)) as.numeric(style$width_in) else 13.2
h_in <- if (!is.null(style$height_in)) as.numeric(style$height_in) else 8.0
dpi_val <- if (!is.null(style$dpi)) as.integer(style$dpi) else 300L

if (file.exists(file.path(data_dir, "render-group-heatmap.csv"))) {
  rgh <- as.data.frame(readr::read_csv(file.path(data_dir, "render-group-heatmap.csv"), show_col_types = FALSE))
  pts <- rgh %>% dplyr::distinct(group, group_order) %>% dplyr::arrange(group_order)
  onco_df <- data.frame(patient_id = as.character(pts$group), stringsAsFactors = FALSE)

  add_wide <- function(sub_df, use_label = FALSE) {
    if (nrow(sub_df) == 0L) return(NULL)
    feats <- unique(as.character(sub_df$feature[order(sub_df$feature_order)]))
    for (ft in feats) {
      s <- sub_df[sub_df$feature == ft, , drop = FALSE]
      idx <- match(onco_df$patient_id, as.character(s$group))
      if (use_label) {
        onco_df[[ft]] <<- as.character(s$label[idx])
      } else {
        vv <- as.numeric(s$value[idx])
        vv[vv == -999] <- NA_real_
        onco_df[[ft]] <<- vv
      }
    }
  }
  add_wide(rgh[rgh$matrix == "substitution", , drop = FALSE], use_label = FALSE)
  add_wide(rgh[rgh$matrix == "oncoplot", , drop = FALSE], use_label = TRUE)
  add_wide(rgh[rgh$matrix == "cancersea", , drop = FALSE], use_label = FALSE)
  add_wide(rgh[rgh$matrix == "continuous", , drop = FALSE], use_label = FALSE)
  add_wide(rgh[rgh$matrix == "clinical", , drop = FALSE], use_label = TRUE)

  csea_rows <- rgh[rgh$matrix == "cancersea", , drop = FALSE]
  fdr_df <- csea_rows %>%
    dplyr::distinct(feature, feature_order, label, extra) %>%
    dplyr::arrange(feature_order) %>%
    dplyr::transmute(pathway = ifelse(is.na(label) | label == "", sub("^csea_", "", feature), as.character(label)),
                     asterisk = ifelse(is.na(extra), "", as.character(extra)))
  has_sub <- all(c("prop_Indels_other", "prop_Transition", "prop_Transversion") %in% colnames(onco_df))
  sub_already_joined <- TRUE
} else {
  onco_df <- as.data.frame(readr::read_csv(file.path(data_dir, "tcga_oncoplot_cancersea.csv"), show_col_types = FALSE))
  fdr_df  <- as.data.frame(readr::read_csv(file.path(data_dir, "pathway_fdr.csv"), show_col_types = FALSE))
  sub_already_joined <- FALSE
}
stopifnot(nrow(onco_df) >= 20L, nrow(fdr_df) >= 2L, all(is.finite(onco_df$SPP1_TAM_score)))

onco_df <- onco_df %>% dplyr::arrange(SPP1_TAM_score, patient_id)
n_samp  <- nrow(onco_df)

# Optional Substitution proportion track
sub_path <- file.path(data_dir, "substitution_counts.csv")
if (!sub_already_joined) has_sub <- file.exists(sub_path)
ha_top_sub <- NULL
PAL_SUB <- c("Indels/other" = "#E6B84C", "Transition" = "#5D8AA8", "Transversion" = "#D88A8A")
if (has_sub) {
  if (!sub_already_joined) {
    sub_df <- as.data.frame(readr::read_csv(sub_path, show_col_types = FALSE))
    onco_df <- dplyr::left_join(
      onco_df,
      sub_df %>% dplyr::select(patient_id, prop_Indels_other, prop_Transition, prop_Transversion),
      by = "patient_id"
    )
  }
  sub_mat <- as.matrix(onco_df[, c("prop_Indels_other", "prop_Transition", "prop_Transversion")])
  sub_mat[!is.finite(sub_mat)] <- 0
  colnames(sub_mat) <- c("Indels/other", "Transition", "Transversion")
  ha_top_sub <- ComplexHeatmap::HeatmapAnnotation(
    Substitution = ComplexHeatmap::anno_barplot(
      sub_mat,
      gp = grid::gpar(fill = unname(PAL_SUB), col = NA),
      bar_width = 1.0,
      border = TRUE,
      ylim = c(0, 1.05),
      axis_param = list(at = c(0, 0.5, 1), labels = c("0", "0.5", "1"), gp = grid::gpar(fontsize = 6.5, col = "#111111")),
      height = grid::unit(14.5, "mm")
    ),
    annotation_name_side = "right",
    annotation_name_gp   = grid::gpar(fontsize = 8.4, fontface = "bold", col = "#111111"),
    show_legend          = FALSE
  )
}

# 2. Native ComplexHeatmap::oncoPrint Top-N mutated genes (up to 10)
mut_cols  <- grep("^mut_", colnames(onco_df), value = TRUE)
stopifnot(length(mut_cols) >= 2L)
gene_freq <- sapply(mut_cols, function(mc) sum(!is.na(onco_df[[mc]]) & onco_df[[mc]] != "WT" & onco_df[[mc]] != ""))
n_top <- min(10L, length(mut_cols))
top_cols  <- names(sort(gene_freq, decreasing = TRUE))[seq_len(n_top)]
top_genes <- sub("^mut_", "", top_cols)

gene_p <- sapply(top_cols, function(mc) {
  m_bin <- (!is.na(onco_df[[mc]]) & onco_df[[mc]] != "WT" & onco_df[[mc]] != "")
  tbl <- table(m_bin, onco_df$SPP1_TAM_group_median)
  if (nrow(tbl) < 2L || ncol(tbl) < 2L) return(1)
  stats::fisher.test(tbl)$p.value
})
gene_star <- ifelse(gene_p < 0.001, "***", ifelse(gene_p < 0.01, "**", ifelse(gene_p < 0.05, "*", "")))

clean_alt <- function(v) {
  dplyr::case_when(
    is.na(v) | v == "" | v == "WT" ~ "",
    grepl("Missense", v, ignore.case = TRUE) ~ "Missense Mutation",
    grepl("Nonsense", v, ignore.case = TRUE) ~ "Nonsense Mutation",
    grepl("Splice", v, ignore.case = TRUE) ~ "Splice Site",
    grepl("Frame_Shift_Del", v, ignore.case = TRUE) ~ "Frame Shift Del",
    grepl("Frame_Shift_Ins", v, ignore.case = TRUE) ~ "Frame Shift Ins",
    grepl("In_Frame", v, ignore.case = TRUE) ~ "In Frame Del",
    grepl("Multi", v, ignore.case = TRUE) ~ "Multi Hit",
    TRUE ~ "Other"
  )
}

onco_mat <- do.call(rbind, lapply(top_cols, function(mc) clean_alt(onco_df[[mc]])))
rownames(onco_mat) <- paste0(top_genes, gene_star)
colnames(onco_mat) <- onco_df$patient_id

PAL_ALT <- c(
  "Missense Mutation" = "#3A5F82",
  "Splice Site"       = "#E5A468",
  "Nonsense Mutation" = "#C63B2B",
  "Frame Shift Del"   = "#8C6BB1",
  "Frame Shift Ins"   = "#409079",
  "In Frame Del"      = "#D97A6D",
  "Multi Hit"         = "#222222",
  "Other"             = "#7F8C8D"
)

alter_fun <- list(
  background = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.90, gp = grid::gpar(fill = "#F3F5F7", col = NA)),
  "Missense Mutation" = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Missense Mutation"], col = NA)),
  "Splice Site"       = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Splice Site"], col = NA)),
  "Nonsense Mutation" = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Nonsense Mutation"], col = NA)),
  "Frame Shift Del"   = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Frame Shift Del"], col = NA)),
  "Frame Shift Ins"   = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Frame Shift Ins"], col = NA)),
  "In Frame Del"      = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["In Frame Del"], col = NA)),
  "Multi Hit"         = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Multi Hit"], col = NA)),
  "Other"             = function(x, y, w, h) grid::grid.rect(x, y, w, h * 0.88, gp = grid::gpar(fill = PAL_ALT["Other"], col = NA))
)

max_rbar <- max(10, max(gene_freq[top_cols]))
rbar_at  <- unique(round(pretty(c(0, max_rbar), n = 3)))

ht_onco <- ComplexHeatmap::oncoPrint(
  onco_mat,
  name             = "onco_hm",
  alter_fun        = alter_fun,
  col              = PAL_ALT,
  row_order        = seq_len(nrow(onco_mat)),
  column_order     = seq_len(n_samp),
  remove_empty_columns = FALSE,
  remove_empty_rows    = FALSE,
  show_column_names    = FALSE,
  pct_side         = "left",
  pct_gp           = grid::gpar(fontsize = 7.4, col = "#111111"),
  row_names_side   = "right",
  row_names_gp     = grid::gpar(fontsize = 7.6, fontface = "bold.italic", col = "#111111"),
  top_annotation   = ha_top_sub,
  right_annotation = ComplexHeatmap::rowAnnotation(
    rbar = ComplexHeatmap::anno_oncoprint_barplot(
      axis_param = list(side = "top", at = rbar_at, labels = as.character(rbar_at),
                        gp = grid::gpar(fontsize = 6.2, col = "#111111")),
      border = FALSE,
      width  = grid::unit(14, "mm")
    )
  ),
  height           = grid::unit(max(24, n_top * 3.4), "mm"),
  border           = "#333333",
  show_heatmap_legend = FALSE
)

# 3. Uncapped Pathway ssGSEA Z-score Heatmap
csea_cols <- paste0("csea_", fdr_df$pathway)
csea_cols <- intersect(csea_cols, colnames(onco_df))
fdr_use   <- fdr_df[paste0("csea_", fdr_df$pathway) %in% csea_cols, , drop = FALSE]
csea_mat  <- t(scale(as.matrix(onco_df[, paste0("csea_", fdr_use$pathway), drop = FALSE])))
ast_vec   <- if ("asterisk" %in% colnames(fdr_use)) ifelse(is.na(fdr_use$asterisk), "", as.character(fdr_use$asterisk)) else rep("", nrow(fdr_use))
rownames(csea_mat) <- trimws(paste(fdr_use$pathway, ast_vec))
colnames(csea_mat) <- onco_df$patient_id

z_min <- min(csea_mat, na.rm = TRUE)
z_max <- max(csea_mat, na.rm = TRUE)
z_lim <- max(3.5, ceiling(max(abs(c(z_min, z_max))) * 10) / 10)
col_ssgsea <- circlize::colorRamp2(
  c(-z_lim, -1.6, 0, 1.6, z_lim),
  c("#23543A", "#68A07E", "#F3EED9", "#E5BD68", "#A86214")
)

# 4. Aligned Continuous Scatter + Real stats::loess(span=0.75) Vector Overlays
x_idx <- seq_len(n_samp)
safe_loess <- function(y) {
  ok <- is.finite(y)
  if (sum(ok) < 10L || stats::sd(y[ok]) == 0) return(rep(NA_real_, length(y)))
  fit <- tryCatch(stats::loess(y[ok] ~ x_idx[ok], span = 0.75), error = function(e) NULL)
  if (is.null(fit)) return(rep(NA_real_, length(y)))
  stats::predict(fit, newdata = data.frame(x = x_idx))
}
safe_ylim <- function(y, default_lim) {
  ok <- is.finite(y)
  if (!any(ok)) return(default_lim)
  rng <- range(y[ok])
  pad <- max(0.08 * diff(rng), 0.1)
  c(rng[1] - pad, rng[2] + pad)
}

cont_specs <- list()
cont_fits  <- list()
cont_ylims <- list()
cont_labels <- character(0)

add_cont <- function(nm, raw_vec, plot_vec, lbl, forced_ylim = NULL) {
  yl <- if (!is.null(forced_ylim)) forced_ylim else safe_ylim(plot_vec, c(0, 1))
  at_v <- pretty(yl, n = 3)
  at_v <- at_v[at_v >= yl[1] & at_v <= yl[2]]
  cont_specs[[nm]] <<- ComplexHeatmap::anno_points(
    plot_vec, pch = 16, size = grid::unit(0.80, "mm"),
    gp = grid::gpar(col = "#333333"), ylim = yl,
    axis_param = list(at = at_v, gp = grid::gpar(fontsize = 6.2, col = "#111111")),
    border = TRUE, height = grid::unit(9.5, "mm")
  )
  ok <- is.finite(raw_vec)
  fit_v <- if (sum(ok) >= 10L && stats::sd(raw_vec[ok]) > 0) {
    tryCatch({
      df_tmp <- data.frame(x = x_idx[ok], y = raw_vec[ok])
      stats::predict(stats::loess(y ~ x, data = df_tmp, span = 0.75), newdata = data.frame(x = x_idx))
    }, error = function(e) rep(NA_real_, n_samp))
  } else rep(NA_real_, n_samp)
  cont_fits[[nm]]  <<- fit_v
  cont_ylims[[nm]] <<- yl
  cont_labels <<- c(cont_labels, lbl)
}

if ("age" %in% colnames(onco_df)) add_cont("diag_age", onco_df$age, onco_df$age, "Diagnosis Age", c(10, 95))
if ("mutation_count" %in% colnames(onco_df)) add_cont("mut_cnt", onco_df$mutation_count, pmin(onco_df$mutation_count, 60), "Mutation Count", c(0, 65))
add_cont("spp1_cont", onco_df$SPP1_TAM_score, onco_df$SPP1_TAM_score, "SPP1+ TAM")
if ("TM4SF1_Malig_score" %in% colnames(onco_df)) add_cont("tm4_cont", onco_df$TM4SF1_Malig_score, onco_df$TM4SF1_Malig_score, "TM4SF1+ Malig")

ha_cont <- do.call(ComplexHeatmap::HeatmapAnnotation, c(cont_specs, list(
  annotation_label     = cont_labels,
  annotation_name_side = "right",
  annotation_name_gp   = grid::gpar(fontsize = 7.8, fontface = "bold", col = "#111111"),
  gap                  = grid::unit(1.2, "mm")
)))

# 5. Clinical & Stratification Ribbons (tolerates all-NA clinical tracks cleanly!)
get_col <- function(nm) if (nm %in% colnames(onco_df)) onco_df[[nm]] else rep(NA, n_samp)
clin_df <- data.frame(
  Sex = ifelse(is.na(get_col("sex")) | get_col("sex") == "", "NA",
               ifelse(toupper(as.character(get_col("sex"))) == "MALE", "Male", "Female")),
  pT_g = dplyr::case_when(grepl("^T1", as.character(get_col("pT"))) ~ "T1", grepl("^T2", as.character(get_col("pT"))) ~ "T2",
                          grepl("^T3", as.character(get_col("pT"))) ~ "T3", grepl("^T4", as.character(get_col("pT"))) ~ "T4", TRUE ~ "TX"),
  pN_g = dplyr::case_when(grepl("^N0", as.character(get_col("pN"))) ~ "N0", grepl("^N1", as.character(get_col("pN"))) ~ "N1", TRUE ~ "NX"),
  pM_g = dplyr::case_when(as.character(get_col("pM")) == "M0" ~ "M0", as.character(get_col("pM")) == "M1" ~ "M1", TRUE ~ "MX"),
  Stage_g = dplyr::case_when(grepl("Stage IV", as.character(get_col("pStage"))) ~ "Stage IV", grepl("Stage III", as.character(get_col("pStage"))) ~ "Stage III",
                             grepl("Stage II", as.character(get_col("pStage"))) ~ "Stage II", grepl("Stage I", as.character(get_col("pStage"))) ~ "Stage I", TRUE ~ "NA"),
  OS_g  = ifelse(is.na(get_col("OS")), "NA", ifelse(get_col("OS") == 1, "Deceased", "Living")),
  DFS_g = ifelse(is.na(get_col("DFS")), "NA", ifelse(get_col("DFS") == 1, "Recurred", "Disease Free")),
  PFS_g = ifelse(is.na(get_col("PFS")), "NA", ifelse(get_col("PFS") == 1, "Progressed", "Progression Free")),
  SPP1_g = as.character(onco_df$SPP1_TAM_group_median),
  stringsAsFactors = FALSE
)

PAL_CLIN <- list(
  Sex      = c("Female" = "#E8B4BC", "Male" = "#7DA7C4", "NA" = "#E5E5E5"),
  pT       = c("T1" = "#C5E1A5", "T2" = "#81C784", "T3" = "#FFB74D", "T4" = "#E57373", "TX" = "#E0E0E0"),
  pN       = c("N0" = "#90CAF9", "N1" = "#E57373", "NX" = "#E0E0E0"),
  pM       = c("M0" = "#A5D6A7", "M1" = "#C63B2B", "MX" = "#CFD8DC"),
  pStage   = c("Stage I" = "#C5E1A5", "Stage II" = "#81C784", "Stage III" = "#FFB74D", "Stage IV" = "#C63B2B", "NA" = "#E5E5E5"),
  os_stat  = c("Living" = "#86BDC8", "Deceased" = "#C63B2B", "NA" = "#E5E5E5"),
  dfs_stat = c("Disease Free" = "#A8CF87", "Recurred" = "#E5854B", "NA" = "#E5E5E5"),
  pfs_stat = c("Progression Free" = "#92B9DA", "Progressed" = "#D65A5A", "NA" = "#E5E5E5"),
  spp1_grp = c("Low" = "#38759F", "High" = "#C63B2B")
)

ha_clin <- ComplexHeatmap::HeatmapAnnotation(
  Sex      = clin_df$Sex,
  pT       = clin_df$pT_g,
  pN       = clin_df$pN_g,
  pM       = clin_df$pM_g,
  pStage   = clin_df$Stage_g,
  os_stat  = clin_df$OS_g,
  dfs_stat = clin_df$DFS_g,
  pfs_stat = clin_df$PFS_g,
  spp1_grp = clin_df$SPP1_g,
  col      = PAL_CLIN,
  simple_anno_size = grid::unit(3.3, "mm"),
  gap              = grid::unit(0.55, "mm"),
  border           = FALSE,
  show_legend      = FALSE,
  annotation_label     = c("Sex", "pT", "pN", "pM", "pStage", "OS Status", "DFS Status", "PFS Status", "SPP1+ TAM"),
  annotation_name_side = "right",
  annotation_name_gp   = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111")
)

ht_csea_full <- ComplexHeatmap::Heatmap(
  csea_mat,
  name              = "csea_hm",
  col               = col_ssgsea,
  cluster_rows      = FALSE,
  cluster_columns   = FALSE,
  show_column_names = FALSE,
  row_names_side    = "right",
  row_names_gp      = grid::gpar(fontsize = 7.6, col = "#111111"),
  bottom_annotation = c(ha_cont, ha_clin, gap = grid::unit(1.8, "mm")),
  height            = grid::unit(max(26, nrow(csea_mat) * 3.85), "mm"),
  border            = "#333333",
  use_raster        = FALSE,
  show_heatmap_legend = FALSE
)

ht_list <- ht_onco %v% ht_csea_full

mk_lgd <- function(title, named_cols, drop_na = TRUE) {
  if (drop_na) named_cols <- named_cols[names(named_cols) != "NA"]
  ComplexHeatmap::Legend(
    title       = title,
    at          = names(named_cols),
    legend_gp   = grid::gpar(fill = unname(named_cols), col = "#444444", lwd = 0.35),
    title_gp    = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111"),
    labels_gp   = grid::gpar(fontsize = 7.0, col = "#111111"),
    grid_height = grid::unit(2.8, "mm"),
    grid_width  = grid::unit(2.8, "mm"),
    row_gap     = grid::unit(0.5, "mm")
  )
}

lgd_ssgsea <- ComplexHeatmap::Legend(
  title         = "ssGSEA score",
  col_fun       = col_ssgsea,
  at            = c(-4, -2, 0, 2, 4),
  labels        = c("\u22124", "\u22122", "0", "2", "4"),
  title_gp      = grid::gpar(fontsize = 7.6, fontface = "bold", col = "#111111"),
  labels_gp     = grid::gpar(fontsize = 7.0, col = "#111111"),
  legend_height = grid::unit(20, "mm"),
  grid_width    = grid::unit(3.2, "mm")
)

c1_list <- list(mk_lgd("Alterations", PAL_ALT[names(PAL_ALT) != "Other"], drop_na = FALSE))
if (has_sub) c1_list <- c(c1_list, list(mk_lgd("Substitution", PAL_SUB, drop_na = FALSE)))
c1_list <- c(c1_list, list(
  mk_lgd("Sex", PAL_CLIN$Sex), mk_lgd("pT", PAL_CLIN$pT),
  mk_lgd("pN", PAL_CLIN$pN), mk_lgd("pM", PAL_CLIN$pM)
))
col1_lgd <- do.call(ComplexHeatmap::packLegend, c(c1_list, list(direction = "vertical", gap = grid::unit(3.2, "mm"))))

col2_lgd <- ComplexHeatmap::packLegend(
  lgd_ssgsea,
  mk_lgd("pStage", PAL_CLIN$pStage),
  mk_lgd("OS Status", PAL_CLIN$os_stat),
  mk_lgd("DFS Status", PAL_CLIN$dfs_stat),
  mk_lgd("PFS Status", PAL_CLIN$pfs_stat),
  mk_lgd("SPP1+ TAM", PAL_CLIN$spp1_grp, drop_na = FALSE),
  mk_lgd("Missing", c("NA" = "#E5E5E5"), drop_na = FALSE),
  direction = "vertical", gap = grid::unit(2.6, "mm")
)

packed_right <- ComplexHeatmap::packLegend(col1_lgd, col2_lgd, direction = "horizontal", gap = grid::unit(4.5, "mm"))

draw_all <- function() {
  grid::grid.newpage()
  ComplexHeatmap::draw(
    ht_list,
    ht_gap                 = grid::unit(1.8, "mm"),
    annotation_legend_list = list(packed_right),
    annotation_legend_side = "right",
    padding                = grid::unit(c(3.0, 3.0, 4.0, 3.0), "mm"),
    newpage                = FALSE
  )
  for (nm in names(cont_fits)) {
    yf <- cont_fits[[nm]]
    yl <- cont_ylims[[nm]]
    ok <- is.finite(yf)
    if (sum(ok) >= 3L) {
      ComplexHeatmap::decorate_annotation(nm, {
        y_clamped <- pmin(pmax(yf[ok], yl[1]), yl[2])
        grid::grid.lines(
          x  = grid::unit(x_idx[ok], "native"),
          y  = grid::unit(y_clamped, "native"),
          gp = grid::gpar(col = "#111111", lwd = 1.65)
        )
      })
    }
  }
}

grDevices::png(file.path(out_dir, "figure.png"), width = w_in, height = h_in, units = "in", res = dpi_val, bg = "white")
draw_all(); grDevices::dev.off()
grDevices::cairo_pdf(file.path(out_dir, "figure.pdf"), width = w_in, height = h_in, bg = "white")
draw_all(); grDevices::dev.off()
grDevices::svg(file.path(out_dir, "figure.svg"), width = w_in, height = h_in, bg = "white")
draw_all(); grDevices::dev.off()
