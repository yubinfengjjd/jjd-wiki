#!/usr/bin/env Rscript
# ==============================================================================
# Template: notched-box-violin-jitter
# Interfaces: group-continuous-values (required) + slice-group-stats (optional)
# Upstream reference: ying-ge/FigureYa@8d7a02c7d00467c45471139b63620571afebbeba
#   https://github.com/ying-ge/FigureYa/tree/8d7a02c7d00467c45471139b63620571afebbeba/FigureYa162boxViolin
#   FigureYa162boxViolin/FigureYa162boxViolin.Rmd (blob b7dc4adfcbb1859788791a856d66566864546f1f)
#   Author: Xiaofan Lu (Reviewers: Ying Ge, Junyi Shen) | License: CC-BY-NC-SA-4.0
#   https://creativecommons.org/licenses/by-nc-sa/4.0/
#   Academic Citation: Xiaofan Lu, et al. (2025). iMetaMed, 1: e70005.
#                      https://doi.org/10.1002/imm3.70005
# Modifications vs upstream:
#   - Directly retains all FigureYa162 visual layers in native ggplot2:
#     geom_violin (alpha=0.4, black outline 0.8) + geom_boxplot (notch=TRUE,
#     alpha=0.7, linewidth=0.8) + geom_point (shape=21, size=2, fixed-seed
#     position_jitterdodge) + classic axes + no legend + 2-group/multi-group palettes.
#   - Separates statistics from plotting: removes inline wilcox.test / kruskal.test
#     / ggpubr::stat_compare_means / install_dependencies.R; renders P-value text
#     or multi-group pairwise brackets + omnibus label solely from optional
#     precomputed statistics. Exact content identifies the bundled example pair.
#     Other inputs require an explicit stats selection; group and n checks follow.
#   - Use neutral axis labels and space above the data for replacement inputs.
# ==============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(readr)
  library(jsonlite)
  library(grid)
})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(name, default = NULL) {
  i <- match(name, args)
  if (is.na(i) || i >= length(args)) default else args[i + 1L]
}
script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
if (length(script_arg) == 0L) stop("Unable to resolve template root from --file= argument.")
tpl_root   <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[1L]), winslash = "/", mustWork = TRUE)))
data_dir   <- get_arg("--data")
out_dir    <- get_arg("--out")
style_file <- get_arg("--style", NULL)

if (is.null(data_dir) || is.null(out_dir)) {
  stop("Usage: Rscript code/render.R --data <dir> --out <dir> [--style <json>]")
}
if (!dir.exists(data_dir)) stop(sprintf("Input data directory does not exist: %s", data_dir))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

spec_path <- file.path(tpl_root, "spec.json")
if (!file.exists(spec_path)) stop(sprintf("Missing spec.json at template root: %s", spec_path))
spec  <- jsonlite::fromJSON(spec_path, simplifyVector = FALSE)
style <- if (is.null(spec$style)) list() else spec$style
if (!is.null(style_file) && nzchar(style_file)) {
  if (!file.exists(style_file)) stop(sprintf("Style override file does not exist: %s", style_file))
  override <- jsonlite::fromJSON(style_file, simplifyVector = FALSE)
  if (!is.list(override)) stop("Style override JSON must be a JSON object.")
  for (k in names(override)) style[[k]] <- override[[k]]
}

is_nonempty_str <- function(x) !is.null(x) && length(x) == 1L && !is.na(x) && nzchar(trimws(as.character(x)))
get_num <- function(x, default, name, positive = FALSE, min_val = NULL, max_val = NULL) {
  v <- if (is.null(x)) default else suppressWarnings(as.numeric(x))
  if (length(v) != 1L || !is.finite(v)) stop(sprintf("Invalid numeric style.%s.", name))
  if (positive && v <= 0) stop(sprintf("style.%s=%.6g must be > 0.", name, v))
  if (!is.null(min_val) && v < min_val) stop(sprintf("style.%s=%.6g must be >= %.6g.", name, v, min_val))
  if (!is.null(max_val) && v > max_val) stop(sprintf("style.%s=%.6g must be <= %.6g.", name, v, max_val))
  v
}
safe_rel_file <- function(fname, param) {
  if (!is_nonempty_str(fname)) stop(sprintf("style.%s must be a non-empty relative filename.", param))
  f <- as.character(fname)
  if (grepl("(^/|^[A-Za-z]:|\\\\|\\.\\.|^\\.|^https?://)", f)) {
    stop(sprintf("Unsafe style.%s '%s': must be a plain relative filename inside --data.", param, f))
  }
  f
}

# ---- 1. Read & validate observations (explicit group & value mapping) --------
input_file <- safe_rel_file(if (is.null(style$input_file)) "group-continuous-values.csv" else style$input_file, "input_file")
group_col  <- if (is_nonempty_str(style$group_col)) as.character(style$group_col) else "group"
value_col  <- if (is_nonempty_str(style$value_col)) as.character(style$value_col) else "value"
if (identical(group_col, value_col)) stop(sprintf("group_col and value_col cannot both be '%s'.", group_col))

csv_path <- file.path(data_dir, input_file)
if (!file.exists(csv_path)) stop(sprintf("Required input CSV not found in --data: %s", input_file))

raw_df <- as.data.frame(
  readr::read_csv(csv_path, col_types = readr::cols(.default = readr::col_character()),
                  na = character(), show_col_types = FALSE, progress = FALSE, name_repair = "minimal"),
  stringsAsFactors = FALSE
)
hdr <- colnames(raw_df)
if (length(hdr) == 0L || any(!nzchar(hdr))) stop("Input CSV has empty column header(s).")
if (any(duplicated(hdr))) stop(sprintf("Input CSV has duplicate header(s): %s", paste(unique(hdr[duplicated(hdr)]), collapse = ", ")))
if (!(group_col %in% hdr)) stop(sprintf("Missing mapped group column '%s'. Available: [%s]", group_col, paste(hdr, collapse = ", ")))
if (!(value_col %in% hdr)) stop(sprintf("Missing mapped value column '%s'. Available: [%s]", value_col, paste(hdr, collapse = ", ")))
if (nrow(raw_df) == 0L) stop("Input CSV contains 0 data rows.")

na_action <- if (is_nonempty_str(style$na_action)) as.character(style$na_action) else "error"
if (!(na_action %in% c("error", "drop_with_disclosure"))) stop(sprintf("Unsupported style.na_action '%s'.", na_action))
min_group_n <- as.integer(get_num(style$min_group_n, 3L, "min_group_n", positive = TRUE, min_val = 2L))

g_raw <- as.character(raw_df[[group_col]])
g_trim <- trimws(g_raw)
g_missing <- is.na(g_raw) | !nzchar(g_trim) | toupper(g_trim) %in% c("NA", "NAN", "NULL", "NONE")
if (any(g_missing)) {
  stop(sprintf("Found %d row(s) with missing/empty group label in '%s'; refusing to silently drop rows.", sum(g_missing), group_col))
}

v_raw <- as.character(raw_df[[value_col]])
v_trim <- trimws(v_raw)
v_is_na <- is.na(v_raw) | !nzchar(v_trim) | toupper(v_trim) %in% c("NA", "NULL", "NONE")
v_is_nf <- toupper(v_trim) %in% c("NAN", "INF", "+INF", "-INF", "INFINITY", "+INFINITY", "-INFINITY")
if (any(v_is_nf)) stop(sprintf("Found %d non-finite value(s) in '%s'.", sum(v_is_nf), value_col))

v_num <- rep(NA_real_, length(v_trim))
ok_mask <- !v_is_na
if (any(ok_mask)) {
  parsed <- suppressWarnings(as.numeric(v_trim[ok_mask]))
  bad <- is.na(parsed) | !is.finite(parsed)
  if (any(bad)) stop(sprintf("Found %d non-numeric value(s) in '%s' (e.g., %s).", sum(bad), value_col, paste(head(unique(v_trim[ok_mask][bad]), 5L), collapse = ", ")))
  v_num[ok_mask] <- parsed
}

all_raw_groups <- unique(g_raw)
disclosures <- character(0)
dropped_na_by_group <- structure(list(), names = character(0))

if (any(v_is_na)) {
  na_tbl <- table(g_raw[v_is_na])
  na_detail <- paste(sprintf("%s=%d", names(na_tbl), as.integer(na_tbl)), collapse = ", ")
  if (identical(na_action, "error")) {
    stop(sprintf("Found %d missing value(s) in '%s' (%s); refusing silent drop (set style.na_action='drop_with_disclosure' to drop with disclosure).", sum(v_is_na), value_col, na_detail))
  }
  for (nm in names(na_tbl)) dropped_na_by_group[[nm]] <- as.integer(na_tbl[[nm]])
  disclosures <- c(disclosures, sprintf("missing_values_dropped: dropped %d missing row(s) in '%s' (%s).", sum(v_is_na), value_col, na_detail))
}

df <- data.frame(.group = g_raw[!v_is_na], .value = v_num[!v_is_na], stringsAsFactors = FALSE)
lost_groups <- setdiff(all_raw_groups, unique(df$.group))
if (length(lost_groups) > 0L) stop(sprintf("Group(s) [%s] have 0 finite values left; refusing to silently drop group(s).", paste(lost_groups, collapse = ", ")))

# ---- 2. Explicit group ordering & per-group sample / variance checks ---------
group_order_mode <- if (is_nonempty_str(style$group_order)) as.character(style$group_order) else "alphabetical"
if (!(group_order_mode %in% c("alphabetical", "appearance"))) stop(sprintf("Unsupported style.group_order '%s'.", group_order_mode))

obs_groups <- unique(df$.group)
if (!is.null(style$group_levels) && length(style$group_levels) > 0L) {
  grp_levels <- as.character(unlist(style$group_levels, use.names = FALSE))
  if (any(is.na(grp_levels)) || any(!nzchar(trimws(grp_levels))) || any(duplicated(grp_levels))) stop("Invalid or duplicate style.group_levels.")
  unlisted <- setdiff(obs_groups, grp_levels)
  absent   <- setdiff(grp_levels, obs_groups)
  if (length(unlisted) > 0L) stop(sprintf("Observed group(s) missing from style.group_levels: [%s]; refusing silent drop.", paste(unlisted, collapse = ", ")))
  if (length(absent) > 0L)   stop(sprintf("style.group_levels contains absent group(s): [%s]; refusing silent empty level.", paste(absent, collapse = ", ")))
} else if (identical(group_order_mode, "appearance")) {
  grp_levels <- obs_groups
} else {
  grp_levels <- sort(obs_groups, method = "radix")
}
df$.group <- factor(df$.group, levels = grp_levels)
n_groups  <- length(grp_levels)

group_stats <- list()
too_few <- character(0); below_min <- character(0); const_g <- character(0); low_n <- character(0)
for (g in grp_levels) {
  vals <- df$.value[df$.group == g]
  n_i <- length(vals); n_u <- length(unique(vals))
  v_min <- min(vals); v_max <- max(vals); v_sd <- if (n_i >= 2L) stats::sd(vals) else NA_real_
  if (n_i < 2L) too_few <- c(too_few, sprintf("%s (n=%d)", g, n_i))
  else {
    if (n_i < min_group_n) below_min <- c(below_min, sprintf("%s (n=%d < %d)", g, n_i, min_group_n))
    if (n_u < 2L || v_min == v_max || !is.finite(v_sd) || v_sd == 0) const_g <- c(const_g, sprintf("%s (n=%d, val=%.6g)", g, n_i, v_min))
    else if (n_i < 20L) low_n <- c(low_n, sprintf("%s (n=%d)", g, n_i))
  }
  group_stats[[g]] <- list(
    group = g, n = as.integer(n_i), n_unique = as.integer(n_u),
    min = v_min, q1 = unname(stats::quantile(vals, 0.25)), median = stats::median(vals),
    q3 = unname(stats::quantile(vals, 0.75)), max = v_max, mean = mean(vals),
    sd = if (is.finite(v_sd)) v_sd else NULL
  )
}
if (length(too_few) > 0L) stop(sprintf("Group(s) with < 2 observations cannot form violin KDE: %s.", paste(too_few, collapse = "; ")))
if (length(below_min) > 0L) stop(sprintf("Group(s) below min_group_n=%d: %s.", min_group_n, paste(below_min, collapse = "; ")))
if (length(const_g) > 0L) stop(sprintf("Constant (zero-variance) group(s) detected: %s; refusing to drop or fabricate jitter.", paste(const_g, collapse = "; ")))
if (length(low_n) > 0L) disclosures <- c(disclosures, sprintf("small_sample_advisory: group(s) with n < 20 (%s); violin KDE and boxplot notches may be sensitive to sample size.", paste(low_n, collapse = ", ")))

# ---- 3. Optional precomputed stats table (ZERO inline hypothesis testing!) ---
show_stats <- if (is.null(style$show_stats)) TRUE else isTRUE(style$show_stats)
stats_file <- safe_rel_file(if (is.null(style$stats_file)) "slice-group-stats.csv" else style$stats_file, "stats_file")
stats_path <- file.path(data_dir, stats_file)
global_tokens <- c("All", "All_clusters", "Global", "Omnibus")

# Pin the original bytes independently of the example files in a reusable copy.
matches_example <- function(path, checksum) {
  file.exists(path) && identical(unname(tools::md5sum(path)), checksum)
}
example_observations <- identical(c(group_col, value_col), c("group", "value")) &&
  matches_example(csv_path, "73805d4025adae627e155e493d6dbc8f")
example_stats <- matches_example(stats_path, "4ff2cd76c51f5e1e4ac60ffb253f0a3b")
# rwiki stages only explicitly bound tables in a per-run directory under --out.
# A colocated table in ordinary --data, or a previous bindings report, is insufficient.
data_path <- normalizePath(data_dir, winslash = "/", mustWork = TRUE)
binding_report <- file.path(out_dir, "bindings-report.json")
bound_stats <- FALSE
if (identical(dirname(data_path), normalizePath(out_dir, winslash = "/", mustWork = TRUE)) &&
    startsWith(basename(data_path), ".bindings-") && file.exists(binding_report)) {
  staged <- jsonlite::fromJSON(binding_report, simplifyVector = FALSE)
  bound_stats <- any(vapply(staged$tables, function(tab) {
    identical(tab$table_key, "stat_notes") && identical(tab$output_file, stats_file)
  }, logical(1L)))
}
stats_source <- if (example_stats && example_observations) "bundled_example" else
  if (bound_stats) "bindings" else if (!is.null(style$stats_file)) "explicit_file" else "unselected"

pairwise_stats <- data.frame()
omnibus_row    <- NULL
stats_status   <- "omitted"

if (!show_stats) {
  stats_status <- "disabled_by_style"
  disclosures <- c(disclosures, "stat_annotations_omitted: disabled via style.show_stats=false.")
} else if (!file.exists(stats_path)) {
  if (!is.null(style$stats_file)) stop(sprintf("Explicit style.stats_file '%s' not found inside --data.", stats_file))
  stats_status <- "omitted_no_file"
  disclosures <- c(disclosures, sprintf("stat_annotations_omitted: optional '%s' not supplied; rendered violin+boxplot+points without inline testing.", stats_file))
} else if ((example_stats && !example_observations) || identical(stats_source, "unselected")) {
  stats_status <- "omitted_unverified_provenance"
  reason <- if (example_stats) "bundled example statistics require the original observations" else
    "colocated statistics require explicit style.stats_file or a stat_notes binding"
  disclosures <- c(disclosures, sprintf("stat_annotations_omitted: %s.", reason))
} else {
  st <- as.data.frame(readr::read_csv(stats_path, show_col_types = FALSE, progress = FALSE), stringsAsFactors = FALSE)
  if (nrow(st) == 0L) {
    stats_status <- "omitted_empty_file"
    disclosures <- c(disclosures, sprintf("stat_annotations_omitted: '%s' has 0 rows; skipped statistical labels.", stats_file))
  } else {
    req_st <- c("slice_id", "feature", "group_a", "group_b", "p_value")
    if (!all(req_st %in% colnames(st))) stop(sprintf("Missing required column(s) in %s: %s", stats_file, paste(setdiff(req_st, colnames(st)), collapse = ", ")))
    st$slice_id <- trimws(as.character(st$slice_id))
    st$feature  <- trimws(as.character(st$feature))
    st$group_a  <- trimws(as.character(st$group_a))
    st$group_b  <- trimws(as.character(st$group_b))
    st$p_value  <- suppressWarnings(as.numeric(st$p_value))
    if (any(!is.finite(st$p_value) | st$p_value < 0 | st$p_value > 1)) stop(sprintf("Invalid p_value (must be finite in [0,1]) in %s.", stats_file))
    if (any(duplicated(paste(st$slice_id, st$feature, st$group_a, st$group_b, sep = "\t")))) stop(sprintf("Duplicate (slice_id, feature, group_a, group_b) keys in %s.", stats_file))

    if (is_nonempty_str(style$stat_slice_id)) st <- st[st$slice_id == as.character(style$stat_slice_id), , drop = FALSE]
    if (is_nonempty_str(style$stat_feature))  st <- st[st$feature  == as.character(style$stat_feature),  , drop = FALSE]
    if (nrow(st) == 0L) stop("No matching rows in slice-group-stats.csv after style.stat_slice_id / style.stat_feature filtering.")
    if (length(unique(st$slice_id)) > 1L || length(unique(st$feature)) > 1L) {
      stop("Ambiguous multiple slice_id or feature values in slice-group-stats.csv; disambiguate via style.stat_slice_id / style.stat_feature.")
    }

    has_lbl <- "stat_label" %in% colnames(st)
    has_na  <- "n_a" %in% colnames(st)
    has_nb  <- "n_b" %in% colnames(st)
    obs_n   <- vapply(grp_levels, function(g) group_stats[[g]]$n, integer(1L))
    pair_rows <- list()

    for (i in seq_len(nrow(st))) {
      ga <- st$group_a[i]; gb <- st$group_b[i]; pv <- st$p_value[i]
      lbl <- if (has_lbl && !is.na(st$stat_label[i]) && nzchar(trimws(as.character(st$stat_label[i])))) trimws(as.character(st$stat_label[i])) else ""
      is_omni <- (ga %in% global_tokens && (gb %in% global_tokens || !nzchar(gb)))
      if (is_omni) {
        if (!is.null(omnibus_row)) stop("Multiple omnibus/global rows in slice-group-stats.csv; expected at most 1.")
        if (has_na && !is.na(st$n_a[i]) && as.integer(st$n_a[i]) != nrow(df)) {
          stop(sprintf("Omnibus stat row n_a=%d disagrees with plotted total N=%d; refusing stale stat reuse.", as.integer(st$n_a[i]), nrow(df)))
        }
        omnibus_row <- list(p_value = pv, label = if (nzchar(lbl)) lbl else sprintf("Global P = %s", format(signif(pv, 2), scientific = FALSE)))
      } else {
        if (!(ga %in% grp_levels) || !(gb %in% grp_levels) || identical(ga, gb)) {
          stop(sprintf("Stat row (%s vs %s) does not match distinct plotted groups [%s]; refusing stale or mismatched statistics.", ga, gb, paste(grp_levels, collapse = ", ")))
        }
        if (has_na && !is.na(st$n_a[i]) && as.integer(st$n_a[i]) != obs_n[[ga]]) {
          stop(sprintf("Stat row n_a=%d for '%s' disagrees with plotted n=%d; refusing stale stat reuse.", as.integer(st$n_a[i]), ga, obs_n[[ga]]))
        }
        if (has_nb && !is.na(st$n_b[i]) && as.integer(st$n_b[i]) != obs_n[[gb]]) {
          stop(sprintf("Stat row n_b=%d for '%s' disagrees with plotted n=%d; refusing stale stat reuse.", as.integer(st$n_b[i]), gb, obs_n[[gb]]))
        }
        def_lbl <- if (n_groups == 2L) {
          if (pv < 0.001) "P < 0.001" else sprintf("P = %.3f", pv)
        } else {
          format(signif(pv, 2), scientific = FALSE)
        }
        pair_rows[[length(pair_rows) + 1L]] <- data.frame(
          group_a = ga, group_b = gb, p_value = pv,
          label = if (nzchar(lbl)) lbl else def_lbl, stringsAsFactors = FALSE
        )
      }
    }
    if (length(pair_rows) > 0L) pairwise_stats <- do.call(rbind, pair_rows)
    stats_status <- "applied_precomputed"
  }
}

# ---- 4. Palette resolution (upstream FigureYa162 colors; zero silent recycle)-
pal_two   <- if (!is.null(style$palette_two_group))   as.character(unlist(style$palette_two_group, use.names = FALSE))   else c("#EABF00", "#2874C5")
pal_multi <- if (!is.null(style$palette_multi_group)) as.character(unlist(style$palette_multi_group, use.names = FALSE)) else c("#5bc0eb", "#8693ab", "#FF7FBF", "#F2042C")
pal_ext   <- unique(c(pal_multi, "#2E8B57", "#EABF00", "#7E57C2", "#2874C5", "#D97C42", "#16A085", "#8E44AD", "#34495E"))

resolve_palette <- function(opt, lvls) {
  k <- length(lvls)
  if (is.null(opt) || (length(opt) == 1L && is.character(opt) && identical(opt, "auto"))) {
    if (k == 1L) return(list(values = stats::setNames(pal_two[1L], lvls), mode = "auto_single"))
    if (k == 2L) return(list(values = stats::setNames(pal_two[1:2], lvls), mode = "auto_two_group_jco_gold_blue"))
    if (k <= length(pal_multi)) return(list(values = stats::setNames(pal_multi[seq_len(k)], lvls), mode = "auto_multi_group_upstream"))
    if (k <= length(pal_ext))   return(list(values = stats::setNames(pal_ext[seq_len(k)], lvls), mode = "auto_multi_group_extended"))
    stop(sprintf("Group count (%d) exceeds built-in distinct palette size (%d); pass explicit style.palette (silent recycling disabled).", k, length(pal_ext)))
  }
  if (is.list(opt) && !is.null(names(opt)) && all(nzchar(names(opt)))) {
    miss <- setdiff(lvls, names(opt))
    if (length(miss) > 0L) stop(sprintf("Named style.palette missing group(s): [%s].", paste(miss, collapse = ", ")))
    return(list(values = stats::setNames(vapply(lvls, function(g) as.character(opt[[g]])[1L], character(1L)), lvls), mode = "custom_named"))
  }
  vec <- as.character(unlist(opt, use.names = FALSE))
  if (length(vec) < k) stop(sprintf("Custom style.palette has %d color(s), fewer than %d groups; refusing silent color recycling.", length(vec), k))
  list(values = stats::setNames(vec[seq_len(k)], lvls), mode = "custom_vector")
}
pal_res <- resolve_palette(style$palette, grp_levels)
pal_map <- pal_res$values
if (identical(pal_res$mode, "auto_multi_group_extended")) {
  disclosures <- c(disclosures, sprintf("extended_palette_used: %d groups exceed 4 upstream multi-group colors; appended %d distinct non-repeating colors.", n_groups, n_groups - length(pal_multi)))
}

# ---- 5. Styling, labels & upstream-matched physical sizing -------------------
outline_color    <- if (is_nonempty_str(style$outline_color)) as.character(style$outline_color) else "#000000"
violin_linewidth <- get_num(style$violin_linewidth, 0.8, "violin_linewidth", positive = TRUE)
violin_alpha     <- get_num(style$violin_alpha, 0.4, "violin_alpha", min_val = 0, max_val = 1)
box_notch        <- if (is.null(style$box_notch)) TRUE else isTRUE(style$box_notch)
box_linewidth    <- get_num(style$box_linewidth, 0.8, "box_linewidth", positive = TRUE)
box_alpha        <- get_num(style$box_alpha, 0.7, "box_alpha", min_val = 0, max_val = 1)
point_size       <- get_num(style$point_size, 2.0, "point_size", positive = TRUE)
point_alpha      <- get_num(style$point_alpha, 1.0, "point_alpha", min_val = 0, max_val = 1)
jitter_seed      <- as.integer(get_num(style$jitter_seed, 42L, "jitter_seed"))
font_family      <- if (is_nonempty_str(style$font_family)) as.character(style$font_family) else "sans"
dpi_val          <- as.integer(get_num(style$dpi, 300L, "dpi", positive = TRUE, min_val = 72L))
panel_border_on  <- isTRUE(style$panel_border)

title_txt <- if (is_nonempty_str(style$title)) as.character(style$title) else NULL
xlab_txt  <- if (is_nonempty_str(style$xlab))  as.character(style$xlab)  else ""
ylab_base <- if (!is.null(style$ylab)) as.character(style$ylab) else
  if (example_observations) "Estimated IC50 for Paclitaxel" else value_col
unit_txt  <- if (is_nonempty_str(style$unit))  trimws(as.character(style$unit)) else ""
ylab_str  <- if (nzchar(unit_txt) && !grepl(unit_txt, ylab_base, fixed = TRUE)) sprintf("%s (%s)", ylab_base, unit_txt) else ylab_base
ylab_obj  <- if (identical(ylab_str, "Estimated IC50 for Paclitaxel")) expression("Estimated IC"[50]~" for Paclitaxel") else ylab_str

max_ch <- max(nchar(grp_levels, type = "width"))
x_angle <- if (!is.null(style$x_text_angle)) get_num(style$x_text_angle, 0, "x_text_angle", min_val = -90, max_val = 90) else if (n_groups <= 2L && max_ch <= 14L) 0 else 45
x_hjust <- if (x_angle > 0) 1 else if (x_angle < 0) 0 else 0.5
axis_title_size <- if (!is.null(style$axis_title_size)) get_num(style$axis_title_size, 12, "axis_title_size", positive = TRUE) else if (n_groups <= 2L) 12 else 15
axis_text_size  <- get_num(style$axis_text_size, 10, "axis_text_size", positive = TRUE)
x_text_size     <- if (!is.null(style$x_text_size)) get_num(style$x_text_size, 10, "x_text_size", positive = TRUE) else if (n_groups <= 2L && x_angle == 0) 10 else max(9.0, min(12.0, 12.0 - max(0, max_ch - 14) * 0.14))
title_size      <- get_num(style$title_size, 13, "title_size", positive = TRUE)

stat_display <- if (is_nonempty_str(style$stat_display)) as.character(style$stat_display) else "auto"
if (!(stat_display %in% c("auto", "text", "brackets"))) stop(sprintf("Unsupported style.stat_display '%s'.", stat_display))
if (identical(stat_display, "text") && nrow(pairwise_stats) > 1L) {
  stop("style.stat_display='text' supports one pairwise comparison; use 'auto' or 'brackets' to display all comparisons.")
}
use_brackets <- (nrow(pairwise_stats) > 0L) && (identical(stat_display, "brackets") || (identical(stat_display, "auto") && (n_groups > 2L || nrow(pairwise_stats) > 1L)))
use_top_text <- (nrow(pairwise_stats) == 1L) && !use_brackets

req_w_in <- if (n_groups <= 2L && max_ch <= 14L) 4.5 else max(6.0, 1.8 + n_groups * 1.05 + max(0, max_ch - 16) * 0.03)
req_h_in <- if (n_groups <= 2L && x_angle == 0 && !use_brackets) 4.0 else max(6.0, 4.6 + nrow(pairwise_stats) * 0.16 + min(max_ch, 32) * (if (abs(x_angle) > 0) 0.06 else 0.02))
if (!is.null(title_txt)) req_h_in <- req_h_in + 0.35

w_in <- if (!is.null(style$width_in)) get_num(style$width_in, req_w_in, "width_in", positive = TRUE) else round(req_w_in, 2)
h_in <- if (!is.null(style$height_in)) get_num(style$height_in, req_h_in, "height_in", positive = TRUE) else round(req_h_in, 2)
if (!is.null(style$max_width_in)  && w_in > get_num(style$max_width_in,  w_in, "max_width_in",  positive = TRUE)) stop(sprintf("Required width %.2f in exceeds max_width_in.", w_in))
if (!is.null(style$max_height_in) && h_in > get_num(style$max_height_in, h_in, "max_height_in", positive = TRUE)) stop(sprintf("Required height %.2f in exceeds max_height_in.", h_in))

# ---- 6. Directly adapted FigureYa162boxViolin native ggplot2 layers ----------
fmt_minus <- function(x) gsub("-", "\u2212", format(x, trim = TRUE, scientific = FALSE), fixed = TRUE)
left_margin_pt <- if (abs(x_angle) > 0 && max_ch > 14L) max(5.5, round((max_ch - 10L) * 1.8)) else 5.5

p <- ggplot2::ggplot(data = df, ggplot2::aes(x = .group, y = .value, fill = .group)) +
  ggplot2::scale_fill_manual(values = pal_map, guide = "none") +
  ggplot2::geom_violin(
    alpha = violin_alpha,
    position = ggplot2::position_dodge(width = 0.75),
    linewidth = violin_linewidth,
    color = outline_color
  ) +
  ggplot2::geom_boxplot(
    notch = box_notch,
    outlier.shape = NA,
    color = outline_color,
    linewidth = box_linewidth,
    alpha = box_alpha
  ) +
  ggplot2::geom_point(
    shape = 21,
    size = point_size,
    position = ggplot2::position_jitterdodge(seed = jitter_seed),
    color = outline_color,
    alpha = point_alpha
  ) +
  ggplot2::scale_y_continuous(labels = fmt_minus) +
  ggplot2::theme_classic(base_family = font_family) +
  ggplot2::labs(title = title_txt, x = xlab_txt, y = ylab_obj) +
  ggplot2::theme(
    plot.background   = ggplot2::element_rect(fill = "white", color = NA),
    panel.background  = ggplot2::element_rect(fill = "white", color = NA),
    panel.border      = if (panel_border_on) ggplot2::element_rect(color = "black", fill = NA, linewidth = 0.25) else ggplot2::element_blank(),
    axis.ticks        = ggplot2::element_line(linewidth = 0.2, color = "black"),
    axis.ticks.length = grid::unit(0.2, "cm"),
    legend.position   = "none",
    plot.title        = ggplot2::element_text(size = title_size, face = "bold", hjust = 0.5, color = "black"),
    axis.title        = ggplot2::element_text(size = axis_title_size, color = "black"),
    axis.text         = ggplot2::element_text(size = axis_text_size, color = "black"),
    axis.text.x       = ggplot2::element_text(angle = x_angle, hjust = x_hjust, size = x_text_size, color = "black"),
    plot.margin       = ggplot2::margin(5.5, 5.5, 5.5, left_margin_pt)
  )

# ---- 7. Precomputed statistical annotations (ZERO inline testing) ------------
yr    <- range(df$.value)
yspan <- max(diff(yr), 1e-6)
rendered_stat_annotations <- list()

if (use_top_text) {
  y_txt <- if (!is.null(style$stat_text_y)) get_num(style$stat_text_y, yr[2], "stat_text_y") else
    if (identical(stats_source, "bundled_example")) yr[2] - 0.015 * yspan else yr[2] + 0.12 * yspan
  txt_sz <- get_num(style$stat_text_size, 6.0, "stat_text_size", positive = TRUE)
  p <- p + ggplot2::annotate(geom = "text", size = txt_sz, x = (n_groups + 1) / 2, y = y_txt, label = pairwise_stats$label[1L], color = "black")
  rendered_stat_annotations[[length(rendered_stat_annotations) + 1L]] <- list(
    kind = "two_group_text", group_a = pairwise_stats$group_a[1L], group_b = pairwise_stats$group_b[1L],
    p_value = pairwise_stats$p_value[1L], label = pairwise_stats$label[1L], x = (n_groups + 1) / 2, y = y_txt
  )
} else if (use_brackets) {
  br_sz <- get_num(style$bracket_text_size, 3.88, "bracket_text_size", positive = TRUE)
  step_y <- 0.125 * yspan
  tip_h  <- 0.032 * yspan
  base_y <- yr[2] + 0.035 * yspan
  seg_list <- list(); txt_list <- list()
  for (i in seq_len(nrow(pairwise_stats))) {
    x1 <- match(pairwise_stats$group_a[i], grp_levels)
    x2 <- match(pairwise_stats$group_b[i], grp_levels)
    xa <- min(x1, x2); xb <- max(x1, x2)
    yi <- base_y + (i - 1L) * step_y
    seg_list[[length(seg_list) + 1L]] <- data.frame(x = c(xa, xa, xb), xend = c(xb, xa, xb), y = c(yi, yi, yi), yend = c(yi, yi - tip_h, yi - tip_h))
    txt_list[[length(txt_list) + 1L]] <- data.frame(x = (xa + xb) / 2, y = yi + 0.022 * yspan, label = pairwise_stats$label[i], stringsAsFactors = FALSE)
    rendered_stat_annotations[[length(rendered_stat_annotations) + 1L]] <- list(
      kind = "pairwise_bracket", group_a = pairwise_stats$group_a[i], group_b = pairwise_stats$group_b[i],
      p_value = pairwise_stats$p_value[i], label = pairwise_stats$label[i], y = yi
    )
  }
  seg_df <- do.call(rbind, seg_list)
  txt_df <- do.call(rbind, txt_list)
  p <- p +
    ggplot2::geom_segment(data = seg_df, ggplot2::aes(x = x, xend = xend, y = y, yend = yend), inherit.aes = FALSE, color = "black", linewidth = 0.35) +
    ggplot2::geom_text(data = txt_df, ggplot2::aes(x = x, y = y, label = label), inherit.aes = FALSE, color = "black", size = br_sz, vjust = 0)
}

if (!is.null(omnibus_row)) {
  omni_y <- if (!is.null(style$omnibus_y)) get_num(style$omnibus_y, yr[1], "omnibus_y") else yr[1]
  omni_sz <- get_num(style$bracket_text_size, 3.88, "bracket_text_size", positive = TRUE)
  p <- p + ggplot2::annotate(geom = "text", x = 0.72, y = omni_y, hjust = 0, vjust = 0.2, label = omnibus_row$label, size = omni_sz, color = "black")
  rendered_stat_annotations[[length(rendered_stat_annotations) + 1L]] <- list(
    kind = "omnibus_text", p_value = omnibus_row$p_value, label = omnibus_row$label, x = 0.72, y = omni_y
  )
}

# ---- 8. Post-build layer & group integrity verification ----------------------
gb <- ggplot2::ggplot_build(p)
vln_built <- gb$data[[1L]]
box_built <- gb$data[[2L]]
pts_built <- gb$data[[3L]]
expected_x <- seq_len(n_groups)
if (!identical(sort(unique(as.integer(round(vln_built$x)))), expected_x)) stop("Violin layer dropped or misaligned group(s).")
if (!identical(sort(unique(as.integer(round(box_built$x)))), expected_x)) stop("Boxplot layer dropped or misaligned group(s).")
if (nrow(pts_built) != nrow(df)) stop(sprintf("Point layer row count (%d) disagrees with plotted observations (%d).", nrow(pts_built), nrow(df)))

if (box_notch) {
  notch_outside <- box_built$notchlower < box_built$lower | box_built$notchupper > box_built$upper
  if (any(notch_outside)) {
    groups <- grp_levels[as.integer(box_built$x[notch_outside])]
    details <- vapply(groups, function(g) sprintf("%s (n=%d)", g, group_stats[[g]]$n), character(1L))
    disclosures <- c(disclosures, sprintf("notch_outside_hinges: %s; ggplot2 drew the notch beyond the box hinges.", paste(details, collapse = ", ")))
  }
}

for (idx in seq_len(n_groups)) {
  g <- grp_levels[idx]
  sub_v <- vln_built[as.integer(round(vln_built$x)) == idx, , drop = FALSE]
  group_stats[[g]]$kde_points      <- as.integer(nrow(sub_v))
  group_stats[[g]]$kde_max_density <- max(sub_v$density)
  group_stats[[g]]$fill_color      <- unname(pal_map[[g]])
}

# ---- 9. Export PNG + vector PDF + vector SVG + diagnostics receipt -----------
ggplot2::ggsave(file.path(out_dir, "figure.png"), plot = p, width = w_in, height = h_in, dpi = dpi_val, bg = "white")
ggplot2::ggsave(file.path(out_dir, "figure.pdf"), plot = p, width = w_in, height = h_in, device = grDevices::cairo_pdf, bg = "white")
if (requireNamespace("svglite", quietly = TRUE)) {
  ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = svglite::svglite, bg = "white")
  svg_dev <- "svglite"
} else {
  ggplot2::ggsave(file.path(out_dir, "figure.svg"), plot = p, width = w_in, height = h_in, device = grDevices::svg, bg = "white")
  svg_dev <- "grDevices::svg"
}

summary_payload <- list(
  template_id = "notched-box-violin-jitter",
  input_file = input_file,
  stats_status = stats_status,
  stats_source = if (identical(stats_status, "applied_precomputed")) stats_source else NULL,
  column_mapping = list(group = group_col, value = value_col),
  n_rows_input = as.integer(nrow(raw_df)),
  n_rows_plotted = as.integer(nrow(df)),
  n_groups = as.integer(n_groups),
  group_order = grp_levels,
  layers_verified = list(
    violin = TRUE,
    notched_boxplot = box_notch,
    jittered_points_n = as.integer(nrow(pts_built)),
    jitter_seed = jitter_seed,
    stat_annotations_n = as.integer(length(rendered_stat_annotations))
  ),
  palette_mode = pal_res$mode,
  palette_used = as.list(pal_map),
  dropped_na_by_group = dropped_na_by_group,
  groups = unname(group_stats),
  stat_annotations = rendered_stat_annotations,
  params_used = list(
    title = if (is.null(title_txt)) "" else title_txt,
    xlab = xlab_txt, ylab = ylab_str, unit = unit_txt,
    violin_linewidth = violin_linewidth, violin_alpha = violin_alpha,
    box_notch = box_notch, box_linewidth = box_linewidth, box_alpha = box_alpha,
    point_size = point_size, point_alpha = point_alpha, jitter_seed = jitter_seed,
    x_text_angle = x_angle, axis_title_size = axis_title_size,
    axis_text_size = axis_text_size, x_text_size = x_text_size,
    width_in = w_in, height_in = h_in, dpi = dpi_val, svg_device = svg_dev
  ),
  disclosures = as.list(disclosures)
)
jsonlite::write_json(summary_payload, file.path(out_dir, "render-summary.json"), auto_unbox = TRUE, pretty = TRUE, digits = 6)
if (length(disclosures) > 0L) for (d in disclosures) message("[disclosure] ", d)
