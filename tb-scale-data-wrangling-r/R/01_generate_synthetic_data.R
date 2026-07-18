## =============================================================================
## 01_generate_synthetic_data.R
## Builds a synthetic multi-gigabyte transactional dataset and writes it to
## disk as CSV. In real coursework you would point RAW_CSV_PATH at an actual
## transactional export instead of generating one -- this script exists so
## the pipeline is fully reproducible without an external data source.
## =============================================================================

generate_transactions <- function(n = N_ROWS,
                                   n_customers = N_CUSTOMERS,
                                   n_products  = N_PRODUCTS,
                                   n_stores    = N_STORES,
                                   seed        = SEED) {
  set.seed(seed)

  categories <- c("Electronics", "Grocery", "Apparel", "Home & Garden",
                   "Sports", "Toys", "Health & Beauty", "Automotive")
  payment_methods <- c("credit_card", "debit_card", "cash", "wallet", "gift_card")
  regions <- c("North", "South", "East", "West", "Central")

  start_date <- as.Date("2022-01-01")
  end_date   <- as.Date("2025-12-31")
  date_span  <- as.integer(end_date - start_date)

  dt <- data.table(
    transaction_id = seq_len(n),
    customer_id    = sample.int(n_customers, n, replace = TRUE),
    store_id       = sample.int(n_stores, n, replace = TRUE),
    product_id     = sample.int(n_products, n, replace = TRUE),
    category       = sample(categories, n, replace = TRUE,
                             prob = c(.20, .22, .15, .12, .10, .08, .08, .05)),
    region         = sample(regions, n, replace = TRUE),
    payment_method = sample(payment_methods, n, replace = TRUE,
                             prob = c(.42, .28, .12, .13, .05)),
    txn_date       = start_date + sample.int(date_span, n, replace = TRUE),
    quantity       = sample.int(5, n, replace = TRUE, prob = c(.5, .25, .13, .07, .05)),
    unit_price     = round(runif(n, min = 1.99, max = 499.99), 2)
  )

  ## Derived column computed at generation time -- deliberately left OUT of
  ## the initial write so 05_inplace_updates.R can add it in place later.
  dt
}

write_raw_csv <- function(dt, path = RAW_CSV_PATH) {
  t0 <- Sys.time()
  fwrite(dt, path)  # fwrite is multi-threaded and avoids R-level copies
  elapsed <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  size_mb <- file.size(path) / (1024^2)
  cat(sprintf(
    "[generate] wrote %s rows -> %s (%.1f MB) in %.2fs\n",
    format(nrow(dt), big.mark = ","), path, size_mb, elapsed
  ))
  invisible(path)
}

## Only regenerate if the file doesn't already exist -- avoids re-paying the
## generation cost every time main_pipeline.R is re-run during development.
if (!file.exists(RAW_CSV_PATH)) {
  txn <- generate_transactions()
  write_raw_csv(txn)
  rm(txn)  # drop the in-memory copy; 02_ingest_data.R re-reads from disk
  invisible(gc(verbose = FALSE))
} else {
  cat(sprintf("[generate] %s already exists, skipping generation\n", RAW_CSV_PATH))
}
