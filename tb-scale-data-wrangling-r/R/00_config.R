## =============================================================================
## 00_config.R
## Global configuration for the pipeline: paths, sizing, and reproducibility.
##
## N_ROWS controls the size of the synthetic transactional dataset.
##   - 2,000,000   rows  -> quick demo run       (~150-200 MB on disk)
##   - 50,000,000  rows  -> "multi-gigabyte" run  (~4-5 GB on disk)
##   - 500,000,000 rows  -> stress test           (~40-50 GB on disk, needs a
##                          machine with matching RAM/disk; see README section
##                          "Scaling to true terabyte-scale data")
##
## Override at the command line without editing this file, e.g.:
##   Rscript main_pipeline.R --n_rows=50000000
## =============================================================================

suppressPackageStartupMessages(library(data.table))

## ---- Reproducibility -------------------------------------------------------
SEED <- 42L
set.seed(SEED)

## ---- Sizing ------------------------------------------------------------
args <- commandArgs(trailingOnly = TRUE)
n_arg <- grep("^--n_rows=", args, value = TRUE)

N_ROWS <- if (length(n_arg) == 1) {
  as.integer(sub("^--n_rows=", "", n_arg))
} else {
  2e6L  # default: fast demo size, bump this up (or pass --n_rows=) for a
        # true multi-gigabyte run
}

N_CUSTOMERS <- max(1000L, as.integer(N_ROWS / 40))
N_PRODUCTS  <- 2000L
N_STORES    <- 250L

## ---- Paths -------------------------------------------------------------
PROJECT_ROOT  <- normalizePath(".", mustWork = FALSE)
DATA_DIR      <- file.path(PROJECT_ROOT, "data")
OUTPUT_DIR    <- file.path(PROJECT_ROOT, "output")
RAW_CSV_PATH  <- file.path(DATA_DIR, "transactions.csv")
REPORT_PATH   <- file.path(OUTPUT_DIR, "pipeline_report.txt")

dir.create(DATA_DIR,   showWarnings = FALSE, recursive = TRUE)
dir.create(OUTPUT_DIR, showWarnings = FALSE, recursive = TRUE)

## ---- Threading -----------------------------------------------------------
## data.table parallelises fread/fwrite/grouping across available cores.
## setDTthreads(0) uses all logical cores detected by data.table itself.
setDTthreads(0)

cat(sprintf(
  "[config] N_ROWS=%s | threads=%d | data.table v%s\n",
  format(N_ROWS, big.mark = ","),
  getDTthreads(),
  as.character(packageVersion("data.table"))
))
