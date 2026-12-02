# CFPB consumer complaints: a dbt project

This project rebuilds the data model behind my CFPB complaints Power BI report as a tested dbt pipeline. It turns about 1.4 million consumer complaints from the Consumer Financial Protection Bureau into a star schema that Power BI reads directly, and it keeps a history of how each complaint's status changes over time.

**Tools:** dbt Core 1.12, DuckDB, dbt_utils, SQLFluff, Git, Power BI

## The problem it solves

In August 2023 the CFPB retired its "Credit card or prepaid card" product and split it into "Credit card" and "Prepaid card." Without a fix, credit card complaints look like they started in late 2023. A mapping seed sends the old category's credit card rows to the new name, so the trend runs continuously from January 2023. Prepaid cards are left out because they aren't one of the four products this report covers.

## How it's built

![Lineage graph](images/lineage_graph.png)

- **Staging** (`stg_cfpb__complaints`): renames columns, sets data types, turns blank text into nulls, and removes duplicate complaint IDs.
- **Intermediate** (`int_complaints__products_remapped`): applies the product fix using the `product_mapping` seed.
- **Marts:** `fct_complaints` (one row per complaint, built incrementally with a 30-day lookback) and five dimensions: product, issue, company, state (with population from a seed), and date (built with `dbt_utils.date_spine`).
- **Snapshot** (`complaints_snapshot`): records each time a company's response changes, for example from "In progress" to "Closed with explanation." Old versions are kept with the date they stopped being true.
- **History** (`int_complaint_history__products_remapped` and `fct_complaint_status_history`): applies the same product fix to the snapshot and turns it into a history table with `valid_from`, `valid_to` and `is_current`, so you can see any complaint's status on any date.

## What the snapshot captured

Between my first snapshot on November 15, 2026 and a refresh on December 2, 2026, **4,802 complaints changed status**:

- 4,751 went from "In progress" to a closed response.
- 49 that were marked "Untimely response" changed afterward.
- 2 that were already closed changed again.

The CFPB's own download only shows each complaint's latest status, so this history isn't available from the source.

To compare complaint statuses on any past date with today, run `dbt show --select status_changes_since` (in `analyses/`).

## What the data taught me

- **Complaints are published late.** The CFPB publishes a complaint after the company responds, or after about 15 days. For complaints received October 1 to November 15, the data held 52,111 on November 15 and 68,955 by December 2. The most recent weeks of any CFPB chart are always undercounted.
- **Complaints can be deleted.** One complaint disappeared from the CFPB data between refreshes. The incremental fact table kept its old copy, because incremental models add and update rows but never delete them. The relationships test from `fct_complaints` to `dim_company` caught it, because that complaint was its company's only one. A full refresh removed it.
- **The snapshot doesn't mark deletions.** dbt can close out deleted rows (`hard_deletes: invalidate`), but I left it off. My source is manual CSV downloads, so a file with a different date range would look like thousands of deletions. Missing the rare real deletion is the smaller risk.

## Testing and quality

Every `dbt build` tests the models as it builds them. The tests cover unique and not-null keys, the list of allowed products, relationships from the fact table to every dimension, and no complaint with more than one current row in the history table. If a test fails, the models that depend on it are skipped, so bad data never reaches the report. SQLFluff checks the SQL style.

## Run it yourself

1. Install Python, then run `pip install dbt-duckdb`.
2. Download complaints as CSV files from the CFPB complaint database (https://www.consumerfinance.gov/data-research/consumer-complaints/) into `C:/dbt/cfpb_data`, or change the path in `models/staging/_sources.yml`.
3. Run `dbt deps`, then `dbt build`.
4. Run `dbt run-operation export_marts --target prod` to write the marts as Parquet files for Power BI.

## Refreshing the data

Download the newest complaints and **replace** the matching CSV file in `C:/dbt/cfpb_data`. Never remove a file, only replace it. Then run `dbt build --full-refresh`. The full refresh rebuilds the fact table from the current files, which clears out deleted complaints. It doesn't reset the snapshot, so the status history is kept.
