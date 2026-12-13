args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1L) stop("usage: Rscript check_rwiki_table.R <rwiki_table.R>")
source(args[[1L]])

expect_error <- function(fun, pattern) {
  err <- tryCatch({ fun(); NULL }, error = function(e) e)
  if (!inherits(err, "error")) {
    stop(sprintf("expected an error matching '%s', but the call succeeded", pattern))
  }
  msg <- conditionMessage(err)
  if (!grepl(pattern, msg, ignore.case = TRUE, perl = TRUE)) {
    stop(sprintf("expected error matching '%s', got: %s", pattern, msg))
  }
  invisible(TRUE)
}

write_csv <- function(lines) {
  path <- tempfile(fileext = ".csv")
  writeLines(lines, path, useBytes = TRUE)
  path
}

# rwiki_read_table: positive type preservation and required-column validation.
ok_csv <- write_csv(c(
  "sample_id,group,prob,ord,score",
  "01,A,0.2,1,2.5",
  "1,B,0.8,2,-1.5"
))
df <- rwiki_read_table(
  ok_csv,
  required_cols = c("sample_id", "group", "prob", "ord", "score"),
  char_cols = "sample_id"
)
stopifnot(is.character(df$sample_id), identical(df$sample_id, c("01", "1")))
stopifnot(length(unique(df$sample_id)) == 2L)
stopifnot(is.numeric(df$prob), is.numeric(df$score))

stopifnot(is.numeric(rwiki_read_table(ok_csv, "prob")$prob))
expect_error(function() rwiki_read_table(ok_csv, "absent"), "absent")
extra <- write_csv(c("id,p", "01,1,0.2"))
expect_error(function() rwiki_read_table(extra, c("id", "p"), "id"), "field|column")

dup_csv <- write_csv(c("id,id,prob", "01,1,0.2"))
expect_error(
  function() rwiki_read_table(dup_csv, required_cols = "id"),
  "duplicate header"
)

blank_csv <- write_csv(c("id,group,prob", "01,,0.2", "1,B,0.3"))
expect_error(
  function() rwiki_read_table(blank_csv, required_cols = c("id", "group"), char_cols = "id"),
  "blank|missing|empty"
)

# rwiki_check_prob: finite [0,1], with NA only when explicitly allowed.
prob <- rwiki_check_prob(c("0", "0.5", "1"), "prob")
stopifnot(isTRUE(all.equal(prob, c(0, 0.5, 1))))
expect_error(function() rwiki_check_prob(c(0.5, NaN), "prob"), "finite")
expect_error(function() rwiki_check_prob(c(0.5, Inf), "prob"), "finite")
expect_error(function() rwiki_check_prob(c(0.5, -0.1), "prob"), "0.*1|range")
expect_error(function() rwiki_check_prob(c(0.5, NA), "prob"), "missing|NA")
expect_error(function() rwiki_check_prob(c("0.2", "bad"), "prob"), "invalid numeric")
stopifnot(is.na(rwiki_check_prob(NA, "prob", allow_na = TRUE)))
expect_error(function() rwiki_check_prob(NaN, "prob", TRUE), "finite")
expect_error(function() rwiki_check_prob("unknown", "prob", TRUE), "invalid numeric")
prob_na <- rwiki_check_prob(c(0.5, NA), "prob", allow_na = TRUE)
stopifnot(length(prob_na) == 2L, is.na(prob_na[2L]))

# rwiki_check_int_order: strict finite integer values and opt-in uniqueness.
ord <- rwiki_check_int_order(c("01", "2"), "ord", unique = TRUE)
stopifnot(is.integer(ord), isTRUE(all.equal(ord, c(1L, 2L))))
expect_error(function() rwiki_check_int_order(c(1, 1.5), "ord"), "integer")
expect_error(function() rwiki_check_int_order(c("1", "unknown"), "ord"), "invalid numeric|integer")
expect_error(function() rwiki_check_int_order(c("1", "NA"), "ord"), "missing|NA")
expect_error(function() rwiki_check_int_order(c(1, 1), "ord", unique = TRUE), "duplicate|unique")

# rwiki_check_finite_range: strict numeric conversion with inclusive finite bounds.
score <- rwiki_check_finite_range(c("-1.5", "2"), "score", min = -1.5, max = 2)
stopifnot(isTRUE(all.equal(score, c(-1.5, 2))))
expect_error(function() rwiki_check_finite_range(c(-2, 0), "score", min = -1), "bounds|range")
expect_error(function() rwiki_check_finite_range(c(NA_real_), "score"), "finite|missing|NA")
expect_error(function() rwiki_check_finite_range(c("unknown"), "score"), "invalid numeric")

# rwiki_check_symmetric_pairs: only same-variable square axes use reverse-pair consistency.
square_bad <- data.frame(
  row = c("A", "A", "B", "B"),
  column = c("A", "B", "A", "B"),
  value = c(1, 0.2, 0.9, 1),
  stringsAsFactors = FALSE
)
expect_error(
  function() rwiki_check_symmetric_pairs(square_bad, "row", "column", "value"),
  "reverse pair|conflict"
)

square_ok <- data.frame(
  row = c("A", "A", "B", "B"),
  column = c("A", "B", "A", "B"),
  value = c(1, 0.2, 0.2 + 5e-7, 1),
  stringsAsFactors = FALSE
)
stopifnot(isTRUE(rwiki_check_symmetric_pairs(square_ok, "row", "column", "value")))

square_ok$second <- c(0, 1, 2, 0)
expect_error(function() rwiki_check_symmetric_pairs(
  square_ok, "row", "column", c("value", "second")), "conflict in second")

square_upper_only <- data.frame(
  row = c("A", "A", "B"),
  column = c("A", "B", "B"),
  value = c(1, 0.2, 1),
  stringsAsFactors = FALSE
)
stopifnot(isTRUE(rwiki_check_symmetric_pairs(square_upper_only, "row", "column", "value")))

cross_axis <- data.frame(
  row = c("A", "B", "C"),
  column = c("B", "A", "D"),
  value = c(0.2, 0.9, 0.4),
  stringsAsFactors = FALSE
)
stopifnot(isTRUE(rwiki_check_symmetric_pairs(cross_axis, "row", "column", "value")))

duplicated_directed <- data.frame(
  row = c("A", "A"),
  column = c("B", "B"),
  value = c(0.2, 0.2),
  stringsAsFactors = FALSE
)
expect_error(
  function() rwiki_check_symmetric_pairs(duplicated_directed, "row", "column", "value"),
  "duplicate directed|duplicated"
)
expect_error(
  function() rwiki_check_symmetric_pairs(square_ok, 1, "column", "value"),
  "row_col"
)
expect_error(
  function() rwiki_check_symmetric_pairs(square_ok, c("row", "column"), "column", "value"),
  "row_col"
)
expect_error(
  function() rwiki_check_symmetric_pairs(square_ok, "row", c("column", "row"), "value"),
  "col_col"
)

cat("OK rwiki_table helper contracts\n")
