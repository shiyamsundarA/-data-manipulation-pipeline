## =============================================================================
## 04_grouping_aggregations.R
## Complex grouping aggregations over the keyed table: multi-column by=,
## .SD/.SDcols subsetting, weighted metrics, and top-N-per-group queries.
## All of these read from `txn` without copying it -- data.table's [.data.table
## only ever materialises the (much smaller) *result* of a grouped query.
## =============================================================================

## ---- 1. Multi-column grouped summary ---------------------------------------
## Revenue, order count, and average basket size per region x category.
t0 <- Sys.time()
region_category_summary <- txn[
  , .(
      revenue      = sum(quantity * unit_price),
      n_orders     = .N,
      avg_qty      = mean(quantity),
      distinct_cust = uniqueN(customer_id)
    ),
  by = .(region, category)
][order(-revenue)]
t_summary <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

cat(sprintf("[agg] region x category summary: %d groups in %.3fs\n",
            nrow(region_category_summary), t_summary))

## ---- 2. Chained aggregation: monthly revenue trend per region -------------
t0 <- Sys.time()
monthly_trend <- txn[
  , .(revenue = sum(quantity * unit_price)), by = .(region, month = data.table::month(txn_date), year = data.table::year(txn_date))
][order(region, year, month)]
t_trend <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

cat(sprintf("[agg] monthly trend: %d rows in %.3fs\n", nrow(monthly_trend), t_trend))

## ---- 3. Weighted aggregation: revenue-weighted avg unit price by store ----
t0 <- Sys.time()
store_weighted_price <- txn[
  , .(
      weighted_avg_price = sum(unit_price * quantity) / sum(quantity),
      total_units        = sum(quantity)
    ),
  by = store_id
][order(-total_units)]
t_weighted <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

cat(sprintf("[agg] store-level weighted avg price: %d stores in %.3fs\n",
            nrow(store_weighted_price), t_weighted))

## ---- 4. Top-N per group using .SD ------------------------------------------
## Top 3 highest-revenue product_ids within each category.
## .SD (Subset of Data) + .SDcols keeps the operation column-scoped instead
## of copying every column into each group's evaluation.
t0 <- Sys.time()
txn[, revenue := quantity * unit_price]  # in-place helper column, see 05_*

top3_products_per_category <- txn[
  , .(revenue = sum(revenue)), by = .(category, product_id)
][
  order(category, -revenue)
][
  , head(.SD, 3), by = category
]
t_topn <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

cat(sprintf("[agg] top-3 products per category: %d rows in %.3fs\n",
            nrow(top3_products_per_category), t_topn))

## ---- 5. Multi-metric aggregation over several numeric columns at once ----
## .SDcols lets one aggregation expression sweep across many measure columns
## without hand-writing sum()/mean() calls for each.
t0 <- Sys.time()
multi_metric <- txn[
  , lapply(.SD, sum), by = payment_method, .SDcols = c("quantity", "revenue")
]
t_multi <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

cat(sprintf("[agg] multi-metric .SDcols sweep: %d rows in %.3fs\n",
            nrow(multi_metric), t_multi))

## Persist the key results for the pipeline report / inspection.
fwrite(region_category_summary, file.path(OUTPUT_DIR, "region_category_summary.csv"))
fwrite(top3_products_per_category, file.path(OUTPUT_DIR, "top3_products_per_category.csv"))
