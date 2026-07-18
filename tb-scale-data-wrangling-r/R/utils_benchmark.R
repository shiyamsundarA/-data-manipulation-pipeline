## =============================================================================
## utils_benchmark.R
## Small reproducibility/reporting helpers shared across pipeline stages.
## Kept dependency-free (base R only) so the project has zero external
## package requirements beyond data.table itself.
## =============================================================================

log_stage <- function(stage_name) {
  cat(sprintf("\n== %s ==\n", stage_name))
}

human_bytes <- function(x_bytes) {
  units <- c("B", "KB", "MB", "GB", "TB")
  i <- 1
  while (x_bytes >= 1024 && i < length(units)) {
    x_bytes <- x_bytes / 1024
    i <- i + 1
  }
  sprintf("%.1f %s", x_bytes, units[i])
}

capture_stage_output <- function(expr) {
  # Runs `expr` while capturing everything it cat()s to stdout, so
  # main_pipeline.R can echo it live AND save it into the final report.
  con <- textConnection("captured", "w", local = TRUE)
  sink(con)
  on.exit({ sink(); close(con) })
  force(expr)
  captured
}
