# High-Performance In-Memory Data Wrangling on Terabyte-Scale Arrays

**via `raw data.table` and pointer-level references (R)**

An analytical data-manipulation pipeline that ingests a multi-gigabyte
transactional dataset, builds low-level indices with `setkey()`, runs complex
grouped aggregations, and applies in-place column updates (`:=`) — all
without copying the underlying table in physical RAM.

Built entirely on **base R + `data.table`** (no tidyverse, no extra
dependencies) so the reference-semantics behaviour is never hidden behind an
abstraction layer.

---

## 1. Why `data.table` for this problem

| Concern | `data.frame` / dplyr | `data.table` |
|---|---|---|
| Assignment semantics | copy-on-modify — any `df$x <- ...` or `mutate()` risks allocating a new object | **pass-by-reference** — `dt[, x := ...]` mutates the existing allocation |
| Row/column filtering | vector scan unless you build your own index | `setkey()` sorts in place (radix sort) and enables **binary search** instead of a full scan |
| Grouped aggregation | typically materialises intermediate copies per group | `.SD` / `.SDcols` operate on the existing memory, only the (small) result is newly allocated |
| Large-file ingestion | `read.csv` is single-threaded and row-oriented | `fread()` is multi-threaded and allocates once per column |

This project demonstrates each of those properties concretely, using
in-process memory-address checks (`data.table::address()`, `tracemem()`)
rather than just asserting them.

## 2. Project structure

```
tb-scale-data-wrangling-r/
├── main_pipeline.R                  # orchestrates the full run, writes output/pipeline_report.txt
├── R/
│   ├── 00_config.R                  # sizing, paths, thread count, seed
│   ├── 01_generate_synthetic_data.R # builds the synthetic transactional dataset
│   ├── 02_ingest_data.R             # fread() ingestion
│   ├── 03_setkey_indexing.R         # setkey() / setindex(), keyed vs unkeyed benchmark
│   ├── 04_grouping_aggregations.R   # multi-column by=, .SD/.SDcols, weighted & top-N aggregations
│   ├── 05_inplace_updates.R         # := / set(), address()/tracemem() proof of no-copy
│   └── utils_benchmark.R            # small logging/formatting helpers
├── data/                            # generated CSV lands here (git-ignored)
├── output/                          # results + pipeline_report.txt land here (git-ignored)
├── docs/
│   └── sample_benchmark_10M_rows.txt  # real output from a 10M-row (~650MB) run
├── .gitignore
├── LICENSE
└── README.md
```

## 3. Requirements

- R ≥ 4.0
- `data.table` (only dependency)

```bash
# Debian/Ubuntu
sudo apt-get install r-base-core r-cran-data.table

# or from within R, on any OS
install.packages("data.table")
```

## 4. Running it

```bash
git clone <this-repo-url>
cd tb-scale-data-wrangling-r

# quick demo — 2,000,000 rows, runs in a few seconds
Rscript main_pipeline.R

# multi-gigabyte run — 50,000,000 rows (~4-5 GB on disk)
Rscript main_pipeline.R --n_rows=50000000

# push it further, hardware permitting
Rscript main_pipeline.R --n_rows=200000000
```

Each run:
1. Generates (or reuses, if `data/transactions.csv` already exists) a
   synthetic transactional dataset with `transaction_id`, `customer_id`,
   `store_id`, `product_id`, `category`, `region`, `payment_method`,
   `txn_date`, `quantity`, `unit_price`.
2. Ingests it with `fread()`.
3. Keys/indexes it with `setkey()` and `setindex()`.
4. Runs five grouped-aggregation queries.
5. Adds/updates six columns in place with `:=` and `set()`.
6. Writes `output/pipeline_report.txt`, `output/region_category_summary.csv`,
   `output/top3_products_per_category.csv`, and
   `output/transactions_enriched.csv`.

## 5. Sample output (10,000,000 rows / 650 MB CSV, single core, 4 GB RAM container)

See the full log in [`docs/sample_benchmark_10M_rows.txt`](docs/sample_benchmark_10M_rows.txt). Highlights:

```
[generate] wrote 10,000,000 rows -> transactions.csv (650.7 MB) in 4.73s
[ingest]   read  10,000,000 rows x 10 cols in 3.25s (534.1 MB in memory)

[setkey] key build: 0.926s | unkeyed scan: 0.4940s | keyed lookup: 0.0020s
         -> binary-search lookup is ~250x faster than the vector scan

[inplace] address before := chain: 0x5614583a8330
[inplace] address after  := chain: 0x5614583a8330
[inplace] same allocation? TRUE
[inplace] data.frame copy-on-modify triggered: TRUE   <- contrast case

[pipeline] TOTAL elapsed: 29.38s for 10,000,000 rows
[pipeline] peak object size in memory: 686.7 MB
```

The two `address()` lines are the crux of the assignment brief: after adding
two columns and updating a third via `:=`, the table lives at the **same**
memory address it started at — i.e. no copy of the 10-column,
multi-hundred-megabyte table was ever made. The contrasting `data.frame`
case immediately below it shows R's normal copy-on-modify behaviour
triggering, which is what `:=` exists to avoid.

## 6. Where each requirement from the brief is implemented

| Brief requirement | File | Mechanism |
|---|---|---|
| Ingest a multi-gigabyte transactional dataset | `R/02_ingest_data.R` | `fread()` — multi-threaded, single allocation per column |
| Low-level index keying (`setkey`) | `R/03_setkey_indexing.R` | `setkey()` (physical radix sort) + `setindex()` (secondary index) |
| Complex grouping aggregations | `R/04_grouping_aggregations.R` | multi-column `by=`, `.SD`/`.SDcols`, weighted averages, top-N-per-group |
| In-place column updates (`:=`) without copying | `R/05_inplace_updates.R` | `:=`, `set()`, verified via `data.table::address()` and `tracemem()` |

## 7. Scaling to true terabyte-scale data

This repo's synthetic generator is capped by whatever RAM/disk your machine
has — `data.table` itself still requires the working table to fit in RAM
(that's what makes `:=` viable: there's one allocation to mutate). For data
that doesn't fit in memory at all, the usual next steps beyond this project
are:

- **Chunked ingestion**: read the multi-gigabyte file in row-count chunks
  with `fread(..., skip=, nrows=)`, aggregate each chunk, combine partial
  results (map-reduce style).
- **Disk-backed / memory-mapped columnar formats**: [`fst`](https://www.fst-package.org/)
  gives true random-access memory-mapped reads (only the columns/rows you
  touch are paged in); [`arrow`](https://arrow.apache.org/docs/r/) and
  [`duckdb`](https://duckdb.org/docs/api/r) can query larger-than-RAM
  Parquet files directly with SQL, pushing filters down before anything
  reaches R.
- **`disk.frame`**: partitions a large dataset across many `fst` files on
  disk and exposes a `dplyr`-like interface with lazy, chunked execution.

None of these change the core lesson of this project — reference semantics
and indexing — they just move the same ideas from "fits in RAM" to
"fits on disk."

## 8. Notes on reproducibility

- `R/00_config.R` sets `set.seed(42)`, so the synthetic dataset is identical
  across runs at a given `--n_rows`.
- `setDTthreads(0)` uses every core `data.table` detects; pass
  `--n_rows=` on a multi-core machine to see ingestion/aggregation times
  drop further than the single-core numbers in `docs/`.

## License

MIT — see [`LICENSE`](LICENSE).
