## =============================================================================
## 03_setkey_indexing.R
## Demonstrates low-level index keying with setkey()/setindex() and shows the
## resulting speedup versus an unkeyed vector scan.
##
## setkey(dt, cols) physically reorders dt by `cols` IN PLACE (radix sort,
## O(n)) and attaches a "sorted" attribute data.table uses to binary-search
## instead of scanning every row on subsequent filters/joins. setindex()
## builds the same lookup structure WITHOUT physically reordering rows, which
## is cheaper when you need fast lookups on more than one column.
## =============================================================================

## ---- Baseline: unkeyed filter (vector scan) --------------------------------
bench_unkeyed <- system.time({
  res_scan <- txn[customer_id == 500L]
})

## ---- setkey(): physical reorder + binary-search-able key -------------------
t0 <- Sys.time()
setkey(txn, customer_id)
key_build_secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

bench_keyed <- system.time({
  res_keyed <- txn[.(500L)]  # binary search on the key, not a full scan
})

stopifnot(nrow(res_scan) == nrow(res_keyed))

cat(sprintf(
  "[setkey] key build: %.3fs | unkeyed scan: %.4fs | keyed lookup: %.4fs | key(txn) = %s\n",
  key_build_secs, bench_unkeyed[["elapsed"]], bench_keyed[["elapsed"]],
  paste(key(txn), collapse = ", ")
))

## ---- Secondary index: fast lookups on a 2nd column without re-sorting -----
## Keeps customer_id as the physical sort order but adds a binary-searchable
## index on store_id, useful when queries alternate between both columns.
setindex(txn, store_id)

bench_secondary <- system.time({
  res_store <- txn[store_id == 10L, on = "store_id"]
})

cat(sprintf(
  "[setkey] secondary index lookup (store_id): %.4fs | indices(txn) = %s\n",
  bench_secondary[["elapsed"]], paste(indices(txn), collapse = ", ")
))

## ---- Composite key for the grouping step that follows ----------------------
## Re-keying on (region, category) sets up 04_grouping_aggregations.R to
## group-by those columns via a fast radix-ordered split rather than a hash
## pass over the whole table.
setkey(txn, region, category)
cat(sprintf("[setkey] re-keyed on composite key: %s\n", paste(key(txn), collapse = ", ")))
