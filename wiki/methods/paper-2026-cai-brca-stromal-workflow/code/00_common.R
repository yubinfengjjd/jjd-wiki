# Shared runtime bootstrap for 2026-cai-brca-stromal (zero hardcoded paths; 16 GB RAM serial discipline)
Sys.setenv(
  OPENBLAS_NUM_THREADS = "1",
  OMP_NUM_THREADS = "1",
  MKL_NUM_THREADS = "1",
  VECLIB_MAXIMUM_THREADS = "1",
  NUMEXPR_NUM_THREADS = "1"
)

resolve_paper_root <- function() {
  env_root <- Sys.getenv("PAPER_ROOT", "")
  if (nzchar(env_root) && dir.exists(env_root)) return(normalizePath(env_root, winslash = "/"))
  args <- commandArgs(trailingOnly = FALSE)
  farg <- grep("^--file=", args, value = TRUE)
  if (length(farg) > 0) {
    src_dir <- dirname(normalizePath(sub("^--file=", "", farg[1]), winslash = "/"))
    cand <- dirname(src_dir)
    if (file.exists(file.path(cand, "paper.json"))) return(cand)
  }
  if (file.exists("paper.json")) return(normalizePath(getwd(), winslash = "/"))
  stop("Cannot resolve PAPER_ROOT; set PAPER_ROOT env var or run from paper workspace.")
}

resolve_rwiki_root <- function() {
  w <- Sys.getenv("RWIKI_ROOT", "")
  if (nzchar(w) && dir.exists(w)) return(normalizePath(w, winslash = "/"))
  env_dir <- dirname(dirname(dirname(resolve_paper_root())))
  cand <- normalizePath(file.path(dirname(env_dir), "research-wiki"), winslash = "/", mustWork = FALSE)
  if (dir.exists(file.path(cand, "wiki", "methods"))) return(cand)
  stop("Cannot resolve RWIKI_ROOT; set RWIKI_ROOT env var.")
}

init_r_libs <- function() {
  env_libs <- Sys.getenv("RWIKI_R_LIBS", "")
  if (nzchar(env_libs)) {
    libs <- strsplit(env_libs, .Platform$path.sep, fixed = TRUE)[[1]]
    libs <- libs[nzchar(libs) & dir.exists(libs)]
    if (length(libs) > 0) .libPaths(unique(c(libs, .libPaths())))
  } else {
    env_dir <- dirname(dirname(dirname(resolve_paper_root())))
    cand_libs <- file.path(env_dir, c("R-lib/figureya", "R-lib-scp/4.5"))
    cand_libs <- cand_libs[dir.exists(cand_libs)]
    if (length(cand_libs) > 0) .libPaths(unique(c(cand_libs, .libPaths())))
  }
  Sys.setenv(
    R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep),
    R_LIBS_USER = paste(.libPaths(), collapse = .Platform$path.sep)
  )
}

init_r_libs()
PAPER_ROOT <- resolve_paper_root()
RWIKI_ROOT <- resolve_rwiki_root()
dir.create(file.path(PAPER_ROOT, "data_small", "tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(PAPER_ROOT, "data_small", "objects"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(PAPER_ROOT, "runs"), recursive = TRUE, showWarnings = FALSE)
