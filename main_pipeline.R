#!/usr/bin/env Rscript
## =============================================================================
## main_pipeline.R
## Orchestrates the full high-performance data wrangling pipeline end to end:
##   1. generate/locate the raw transactional dataset
##   2. ingest it with fread()
##   3. build low-level indices with setkey()/setindex()
##   4. run complex grouped aggregations
##   5. apply in-place column updates with :=/set()
##
## Usage:
##   Rscript main_pipeline.R                     # default demo size (2M rows)
##   Rscript main_pipeline.R --n_rows=50000000    # ~5GB-scale run
## =============================================================================

t_pipeline_start <- Sys.time()

## Run this script FROM the project root, e.g.:
##   cd tb-scale-data-wrangling-r && Rscript main_pipeline.R
## (all paths below are relative to the project root)
if (!file.exists("R/00_config.R")) {
  stop("Run this script from the project root directory, e.g.:\n",
       "  cd tb-scale-data-wrangling-r && Rscript main_pipeline.R")
}

source("R/00_config.R")
source("R/utils_benchmark.R")

report_con <- file(REPORT_PATH, open = "wt")
sink(report_con, split = TRUE)  # mirror all cat()/print() output to file + console

log_stage("STAGE 1/5 -- Generate / locate raw dataset")
source("R/01_generate_synthetic_data.R")

log_stage("STAGE 2/5 -- Ingest with fread()")
source("R/02_ingest_data.R")

log_stage("STAGE 3/5 -- setkey() / setindex() low-level indexing")
source("R/03_setkey_indexing.R")

log_stage("STAGE 4/5 -- Complex grouping aggregations")
source("R/04_grouping_aggregations.R")

log_stage("STAGE 5/5 -- In-place (:=) column updates")
source("R/05_inplace_updates.R")

t_pipeline_total <- as.numeric(difftime(Sys.time(), t_pipeline_start, units = "secs"))
cat(sprintf("\n[pipeline] TOTAL elapsed: %.2fs for %s rows\n",
            t_pipeline_total, format(N_ROWS, big.mark = ",")))
cat(sprintf("[pipeline] peak object size in memory: %s\n",
            human_bytes(as.numeric(object.size(txn)))))

sink()
close(report_con)
cat(sprintf("\n[pipeline] full report written to %s\n", REPORT_PATH))
