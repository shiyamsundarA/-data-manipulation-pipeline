## =============================================================================
## 02_ingest_data.R
## Ingests the transactional CSV using fread(). fread() reads directly into a
## data.table using a single contiguous memory allocation per column
## (no intermediate data.frame, no rbind-ing of chunks), which is what makes
## it viable at multi-gigabyte scale.
## =============================================================================

ingest_transactions <- function(path = RAW_CSV_PATH) {
  t0 <- Sys.time()

  txn <- fread(
    path,
    colClasses = list(
      integer   = c("transaction_id", "customer_id", "store_id",
                     "product_id", "quantity"),
      character = c("category", "region", "payment_method"),
      numeric   = "unit_price"
    ),
    showProgress = FALSE
  )

  ## fread() returns character dates by default unless told otherwise;
  ## converting once here (in place, no copy of the whole table) rather
  ## than re-parsing on every downstream access.
  txn[, txn_date := as.IDate(txn_date)]

  elapsed <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  cat(sprintf(
    "[ingest] read %s rows x %d cols in %.2fs (%.1f MB in memory)\n",
    format(nrow(txn), big.mark = ","), ncol(txn), elapsed,
    as.numeric(object.size(txn)) / (1024^2)
  ))

  txn
}

txn <- ingest_transactions()

## data.table objects carry an internal memory address; printing it here
## makes the "pointer-level reference" behaviour concrete and lets later
## scripts prove that := does NOT change this address (no copy), while a
## base-R style txn <- transform(txn, ...) WOULD.
cat(sprintf("[ingest] table memory address: %s\n", data.table::address(txn)))
