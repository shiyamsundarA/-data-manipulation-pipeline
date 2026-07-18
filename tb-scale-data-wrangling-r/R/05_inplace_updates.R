## =============================================================================
## 05_inplace_updates.R
## Demonstrates := (in-place column assignment) and proves, via memory
## addresses, that it modifies the existing allocation instead of copying the
## whole table -- the "pointer-level reference" behaviour referenced in the
## brief. Contrasts this with the copy-on-modify semantics of base R / a
## data.frame doing the equivalent operation.
## =============================================================================

## ---- 1. Prove := does not reallocate the table -----------------------------
addr_before <- data.table::address(txn)

txn[, is_high_value := revenue > 100]              # add a column, in place
txn[quantity >= 4L, bulk_order := TRUE]             # conditional update, in place
txn[is.na(bulk_order), bulk_order := FALSE]         # fill remaining, in place

addr_after <- data.table::address(txn)

cat(sprintf(
  "[inplace] address before := chain: %s\n[inplace] address after  := chain: %s\n[inplace] same allocation? %s\n",
  addr_before, addr_after, identical(addr_before, addr_after)
))

## ---- 2. Contrast with copy-on-modify (base R / data.frame equivalent) -----
## Converting to a plain data.frame and doing the "equivalent" mutation with
## <- forces R's copy-on-modify: a brand-new object is allocated even though
## only one column changed. This is exactly what := is designed to avoid.
df_equiv <- as.data.frame(txn[, .(revenue)])
addr_df_before <- tracemem(df_equiv)
df_equiv$is_high_value <- df_equiv$revenue > 100    # base R: triggers a copy
addr_df_after <- tracemem(df_equiv)
untracemem(df_equiv)

cat(sprintf(
  "[inplace] data.frame copy-on-modify triggered: %s\n",
  !identical(addr_df_before, addr_df_after)
))
rm(df_equiv)

## ---- 3. set() for loop-safe in-place updates -------------------------------
## set() is the function form of := -- useful inside for-loops where `[<-`
## style assignment would otherwise copy on every iteration. Here we apply a
## region-specific discount to unit_price for a handful of promo regions,
## column by column, with zero intermediate copies.
promo_regions <- c("North", "West")
promo_rows <- which(txn$region %in% promo_regions)

t0 <- Sys.time()
set(txn, i = promo_rows, j = "unit_price",
    value = round(txn$unit_price[promo_rows] * 0.9, 2))
set(txn, i = promo_rows, j = "revenue",
    value = txn$quantity[promo_rows] * txn$unit_price[promo_rows])
t_set <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

cat(sprintf("[inplace] set()-based discount applied to %s rows in %.3fs\n",
            format(length(promo_rows), big.mark = ","), t_set))

## ---- 4. Memory footprint check -------------------------------------------
## Because every update above was in place, total resident size grows only
## by the new columns actually added (is_high_value, bulk_order) -- not by a
## full extra copy of the ~10-column original table.
cat(sprintf(
  "[inplace] final table: %s rows x %d cols, %.1f MB in memory\n",
  format(nrow(txn), big.mark = ","), ncol(txn),
  as.numeric(object.size(txn)) / (1024^2)
))

## ---- 5. Persist the wrangled table -----------------------------------------
fwrite(txn, file.path(OUTPUT_DIR, "transactions_enriched.csv"))
cat(sprintf("[inplace] wrote enriched table -> %s\n",
            file.path(OUTPUT_DIR, "transactions_enriched.csv")))
