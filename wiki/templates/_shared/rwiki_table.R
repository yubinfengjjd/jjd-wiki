# Portable table validation helpers for opt-in R templates. No packages required.
# Copy this file into a template's code/ directory as rwiki_table.R; `rwiki use`
# then carries the same local copy with the template. In symmetric-pair checks,
# exactly equal unique row/column label sets are treated as same-variable square
# axes; otherwise the table is treated as a cross-axis rectangle. Only reverse
# pairs already present in the data are compared, because triangular extracts are valid.

.rwiki_fail <- function(...) {
  stop(sprintf(...), call. = FALSE)
}

.rwiki_bad_rows <- function(mask, limit = 5L) {
  rows <- which(mask)
  paste(utils::head(rows, limit), collapse = ",")
}

.rwiki_strict_numeric <- function(vec, name, allow_na = FALSE) {
  if (!is.character(name) || length(name) != 1L || !nzchar(name)) {
    .rwiki_fail("validation column name must be one nonempty string")
  }
  if (is.factor(vec)) vec <- as.character(vec)
  missing <- rep(FALSE, length(vec))

  if (is.numeric(vec)) {
    out <- as.numeric(vec)
    missing <- is.na(out) & !is.nan(out)
  } else if (is.character(vec)) {
    text <- trimws(vec)
    missing <- is.na(vec) | text == "" | toupper(text) == "NA"
    observed <- text[!missing]
    number_re <- "^[+-]?([0-9]+(\\.[0-9]*)?|\\.[0-9]+)([eE][+-]?[0-9]+)?$"
    nonfinite_re <- "^[+-]?(NaN|Inf|Infinity)$"
    valid <- grepl(number_re, observed, perl = TRUE) | grepl(nonfinite_re, observed, perl = TRUE)
    if (any(!valid)) {
      rows <- which(!missing)[!valid]
      .rwiki_fail("%s has invalid numeric text at row(s) %s", name, paste(utils::head(rows, 5L), collapse = ","))
    }
    out <- rep(NA_real_, length(vec))
    out[which(!missing)] <- as.numeric(observed)
  } else {
    .rwiki_fail("%s must be numeric, integer, or character text; got %s", name, class(vec)[1L])
  }

  if (any(missing) && !allow_na) {
    .rwiki_fail("%s has missing/NA value(s) at row(s) %s", name, .rwiki_bad_rows(missing))
  }
  list(x = out, missing = missing)
}

rwiki_read_table <- function(path, required_cols, char_cols = NULL) {
  if (!is.character(path) || length(path) != 1L || !file.exists(path)) {
    .rwiki_fail("input table does not exist: %s", paste(path, collapse = ","))
  }
  if (!is.character(required_cols) || length(required_cols) == 0L ||
      any(!nzchar(required_cols)) || anyDuplicated(required_cols)) {
    .rwiki_fail("required_cols must be unique nonempty column names")
  }
  if (!is.null(char_cols) &&
      (!is.character(char_cols) || any(!nzchar(char_cols)) || anyDuplicated(char_cols))) {
    .rwiki_fail("char_cols must be unique nonempty column names")
  }

  header <- names(utils::read.csv(path, nrows = 0L, check.names = FALSE, stringsAsFactors = FALSE))
  duplicated_header <- unique(header[duplicated(header)])
  if (length(duplicated_header) > 0L) {
    .rwiki_fail("duplicate header column(s): %s", paste(duplicated_header, collapse = ", "))
  }
  missing_required <- setdiff(required_cols, header)
  if (length(missing_required) > 0L) {
    .rwiki_fail("required column(s) absent: %s", paste(missing_required, collapse = ", "))
  }
  missing_char <- setdiff(char_cols, header)
  if (length(missing_char) > 0L) {
    .rwiki_fail("char_cols column(s) absent: %s", paste(missing_char, collapse = ", "))
  }

  col_classes <- NULL
  if (length(char_cols) > 0L) {
    col_classes <- rep("character", length(char_cols))
    names(col_classes) <- char_cols
  }
  df <- utils::read.csv(
    path,
    check.names = FALSE,
    stringsAsFactors = FALSE,
    colClasses = col_classes
  )
  if (nrow(df) == 0L) {
    .rwiki_fail("input table has no data rows: %s", basename(path))
  }
  for (col in required_cols) {
    values <- df[[col]]
    blank <- is.na(values) | (is.character(values) & !nzchar(trimws(values)))
    if (any(blank)) {
      .rwiki_fail("required column '%s' has blank/missing value(s) at row(s) %s", col, .rwiki_bad_rows(blank))
    }
  }
  df
}

rwiki_check_finite_range <- function(vec, name, min = -Inf, max = Inf) {
  if (!is.numeric(min) || length(min) != 1L || is.na(min) ||
      !is.numeric(max) || length(max) != 1L || is.na(max) || min > max) {
    .rwiki_fail("min/max must be single numeric values with min <= max")
  }
  parsed <- .rwiki_strict_numeric(vec, name, allow_na = FALSE)
  x <- parsed$x
  nonfinite <- !is.finite(x)
  if (any(nonfinite)) {
    .rwiki_fail("%s must contain finite numeric values; bad row(s) %s", name, .rwiki_bad_rows(nonfinite))
  }
  outside <- x < min | x > max
  if (any(outside)) {
    .rwiki_fail("%s is outside inclusive bounds [%s, %s] at row(s) %s",
                name, format(min), format(max), .rwiki_bad_rows(outside))
  }
  x
}

rwiki_check_prob <- function(vec, name, allow_na = FALSE) {
  if (!is.logical(allow_na) || length(allow_na) != 1L || is.na(allow_na)) {
    .rwiki_fail("allow_na must be TRUE or FALSE")
  }
  parsed <- .rwiki_strict_numeric(vec, name, allow_na = allow_na)
  x <- parsed$x
  nonfinite <- !is.finite(x) & !parsed$missing
  if (any(nonfinite)) {
    .rwiki_fail("%s must contain finite probability values; bad row(s) %s", name, .rwiki_bad_rows(nonfinite))
  }
  outside <- !parsed$missing & (x < 0 | x > 1)
  if (any(outside)) {
    .rwiki_fail("%s is outside inclusive probability bounds [0, 1] at row(s) %s",
                name, .rwiki_bad_rows(outside))
  }
  x
}

rwiki_check_int_order <- function(vec, name, unique = FALSE) {
  if (!is.logical(unique) || length(unique) != 1L || is.na(unique)) {
    .rwiki_fail("unique must be TRUE or FALSE")
  }
  parsed <- .rwiki_strict_numeric(vec, name, allow_na = FALSE)
  x <- parsed$x
  bad <- !is.finite(x) | x != floor(x) | abs(x) > .Machine$integer.max
  if (any(bad)) {
    .rwiki_fail("%s must contain finite integer values; bad row(s) %s", name, .rwiki_bad_rows(bad))
  }
  out <- as.integer(x)
  if (unique && anyDuplicated(out)) {
    .rwiki_fail("%s has duplicate integer value(s); unique = TRUE", name)
  }
  out
}

.rwiki_pair_key <- function(row_id, col_id) {
  paste0(nchar(row_id, type = "chars"), ":", row_id, "\x1f", nchar(col_id, type = "chars"), ":", col_id)
}

rwiki_check_symmetric_pairs <- function(df, row_col, col_col, value_cols, tol = 1e-6) {
  if (!is.data.frame(df)) .rwiki_fail("df must be a data.frame")
  if (!is.character(row_col) || length(row_col) != 1L || is.na(row_col) ||
      !nzchar(row_col) || !(row_col %in% names(df))) {
    .rwiki_fail("row_col must name one existing column")
  }
  if (!is.character(col_col) || length(col_col) != 1L || is.na(col_col) ||
      !nzchar(col_col) || !(col_col %in% names(df))) {
    .rwiki_fail("col_col must name one existing column")
  }
  if (!is.character(value_cols) || length(value_cols) == 0L || any(!nzchar(value_cols)) ||
      anyDuplicated(value_cols) || !all(value_cols %in% names(df))) {
    .rwiki_fail("value_cols must be unique existing column names")
  }
  if (!is.numeric(tol) || length(tol) != 1L || !is.finite(tol) || tol < 0) {
    .rwiki_fail("tol must be one finite nonnegative number")
  }

  row_id <- as.character(df[[row_col]])
  col_id <- as.character(df[[col_col]])
  bad_axis <- is.na(row_id) | is.na(col_id) | !nzchar(trimws(row_id)) | !nzchar(trimws(col_id))
  if (any(bad_axis)) {
    .rwiki_fail("row/column axis labels have blank/missing value(s) at row(s) %s", .rwiki_bad_rows(bad_axis))
  }
  directed <- data.frame(row_id = row_id, col_id = col_id, stringsAsFactors = FALSE)
  if (anyDuplicated(directed)) {
    .rwiki_fail("duplicate directed row/column pair(s); reverse consistency is ambiguous")
  }

  values <- lapply(value_cols, function(col) {
    parsed <- .rwiki_strict_numeric(df[[col]], col, allow_na = FALSE)$x
    nonfinite <- !is.finite(parsed)
    if (any(nonfinite)) {
      .rwiki_fail("%s must contain finite numeric values; bad row(s) %s", col, .rwiki_bad_rows(nonfinite))
    }
    parsed
  })
  names(values) <- value_cols

  same_variable_square <- setequal(unique(row_id), unique(col_id))
  if (!same_variable_square) {
    return(invisible(TRUE))
  }

  keys <- .rwiki_pair_key(row_id, col_id)
  reverse_keys <- .rwiki_pair_key(col_id, row_id)
  reverse_pos <- match(reverse_keys, keys)
  comparable <- which(!is.na(reverse_pos) & reverse_pos > seq_along(reverse_pos))
  for (i in comparable) {
    j <- reverse_pos[i]
    for (col in value_cols) {
      diff <- abs(values[[col]][i] - values[[col]][j])
      if (diff > tol) {
        .rwiki_fail(
          paste0("reverse pair conflict in %s for %s=%s and %s=%s: ",
                 "(%s,%s)=%s versus (%s,%s)=%s exceeds tol %s"),
          col, row_col, row_id[i], col_col, col_id[i],
          row_id[i], col_id[i], format(values[[col]][i]),
          row_id[j], col_id[j], format(values[[col]][j]), format(tol)
        )
      }
    }
  }
  invisible(TRUE)
}
