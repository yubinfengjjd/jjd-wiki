# Portable table validation helpers for opt-in R templates. No packages required.
# Copy this file into a template's code/ directory as rwiki_table.R; `rwiki use`
# then carries the same local copy with the template. In symmetric-pair checks,
# exactly equal unique row/column label sets are treated as same-variable square
# axes; otherwise the table is treated as a cross-axis rectangle. Only reverse
# pairs already present in the data are compared, because triangular extracts are valid.

.rwiki_fail <- function(...) {
  stop(sprintf(...), call. = FALSE)
}

.rwiki_numeric <- function(vec, name, allow_na = FALSE) {
  if (is.factor(vec)) vec <- as.character(vec)
  if (is.logical(vec) && all(is.na(vec))) vec <- as.numeric(vec)
  if (is.character(vec)) {
    vec <- trimws(vec)
    missing <- is.na(vec) | vec == "" | toupper(vec) == "NA"
    vec[missing] <- NA_character_
    vec <- suppressWarnings(as.numeric(vec))
    bad <- which(!missing & is.na(vec) & !is.nan(vec))
    if (length(bad)) .rwiki_fail("%s has invalid numeric text at row %d", name, bad[1])
  }
  if (!is.numeric(vec)) .rwiki_fail("%s must be numeric", name)
  if (any(is.infinite(vec) | is.nan(vec))) .rwiki_fail("%s must be finite", name)
  if (!allow_na && anyNA(vec)) .rwiki_fail("%s has missing values", name)
  vec
}

rwiki_read_table <- function(path, required_cols, char_cols = NULL) {
  if (!is.character(required_cols) || !length(required_cols) || anyNA(required_cols) ||
      any(!nzchar(required_cols))) .rwiki_fail("required_cols must name at least one column")
  # Read the header as data so R cannot rename duplicate columns or infer row names.
  header <- unlist(utils::read.csv(path, header = FALSE, nrows = 1L,
    colClasses = "character", na.strings = character()), use.names = FALSE)
  if (anyDuplicated(header)) .rwiki_fail("duplicate header: %s", header[anyDuplicated(header)])
  missing <- setdiff(c(required_cols, char_cols), header)
  if (length(missing)) .rwiki_fail("column(s) absent: %s", paste(missing, collapse = ", "))

  classes <- rep(NA_character_, length(header))
  classes[header %in% char_cols] <- "character"
  df <- utils::read.csv(path, check.names = FALSE, row.names = NULL, fill = FALSE,
                        stringsAsFactors = FALSE, colClasses = classes)
  if (!identical(names(df), header)) .rwiki_fail("data fields do not match header columns")
  if (!nrow(df)) .rwiki_fail("input table has no data rows")
  for (col in required_cols) {
    x <- df[[col]]
    bad <- which(is.na(x) | !nzchar(trimws(x)))
    if (length(bad)) .rwiki_fail("%s is blank or missing at row %d", col, bad[1])
  }
  df
}

rwiki_check_finite_range <- function(vec, name, min = -Inf, max = Inf) {
  if (!is.numeric(min) || length(min) != 1L || is.na(min) ||
      !is.numeric(max) || length(max) != 1L || is.na(max) || min > max) {
    .rwiki_fail("min/max must be single numeric values with min <= max")
  }
  x <- .rwiki_numeric(vec, name)
  bad <- which(x < min | x > max)
  if (length(bad)) .rwiki_fail("%s outside bounds [%g, %g] at row %d", name, min, max, bad[1])
  x
}

rwiki_check_prob <- function(vec, name, allow_na = FALSE) {
  x <- .rwiki_numeric(vec, name, allow_na = isTRUE(allow_na))
  bad <- which(x < 0 | x > 1)
  if (length(bad)) .rwiki_fail("%s outside [0, 1] at row %d", name, bad[1])
  x
}

rwiki_check_int_order <- function(vec, name, unique = FALSE) {
  x <- .rwiki_numeric(vec, name)
  if (any(x != floor(x) | abs(x) > .Machine$integer.max)) {
    .rwiki_fail("%s must contain integer values", name)
  }
  if (unique && anyDuplicated(x)) .rwiki_fail("%s has duplicate integer values", name)
  as.integer(x)
}

rwiki_check_symmetric_pairs <- function(df, row_col, col_col, value_cols, tol = 1e-6) {
  if (!is.data.frame(df)) .rwiki_fail("df must be a data.frame")
  for (arg in c("row_col", "col_col")) {
    col <- if (arg == "row_col") row_col else col_col
    if (!is.character(col) || length(col) != 1L || !col %in% names(df)) {
      .rwiki_fail("%s must name one existing column", arg)
    }
  }
  if (!is.character(value_cols) || !length(value_cols) || !all(value_cols %in% names(df))) {
    .rwiki_fail("value_cols must name existing columns")
  }
  if (!is.numeric(tol) || length(tol) != 1L || !is.finite(tol) || tol < 0) {
    .rwiki_fail("tol must be one finite nonnegative number")
  }

  row_id <- as.character(df[[row_col]])
  col_id <- as.character(df[[col_col]])
  if (anyNA(row_id) || anyNA(col_id) || any(!nzchar(trimws(c(row_id, col_id))))) {
    .rwiki_fail("blank/missing axis label")
  }
  if (anyDuplicated(data.frame(row_id, col_id))) .rwiki_fail("duplicate directed pair")
  if (!setequal(row_id, col_id)) return(invisible(TRUE))

  # Encode both axes with the same integer labels to avoid separator collisions.
  labels <- unique(row_id)
  i <- match(row_id, labels)
  j <- match(col_id, labels)
  reverse <- match(paste(j, i), paste(i, j))
  for (col in value_cols) {
    x <- .rwiki_numeric(df[[col]], col)
    bad <- which(abs(x - x[reverse]) > tol)
    if (length(bad)) {
      k <- bad[1]
      .rwiki_fail("reverse pair conflict in %s for (%s,%s): %g vs %g",
                  col, row_id[k], col_id[k], x[k], x[reverse[k]])
    }
  }
  invisible(TRUE)
}
