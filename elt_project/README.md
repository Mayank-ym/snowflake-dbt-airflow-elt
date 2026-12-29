# elt_project: dbt models on Snowflake

Transforms the TPC-H sample data (`snowflake_sample_data.tpch_sf1`) and daily exchange rates
(`bt_db1.raw.exchange_rates`) into fact and dimension tables.

## Lineage

```mermaid
flowchart LR
    orders[(tpch.orders)] --> stg_tpch_orders
    lineitem[(tpch.lineitem)] --> stg_tpch_line_items
    customer[(tpch.customer)] --> stg_tpch_customer
    nation[(tpch.nation)] --> stg_tpch_nation
    region[(tpch.region)] --> stg_tpch_region
    fx[(raw.exchange_rates)] --> stg_exchange_rate
    stg_tpch_orders --> order_items
    stg_tpch_line_items --> order_items
    order_items --> order_items_summary
    stg_tpch_orders --> fct_orders
    order_items_summary --> fct_orders
    stg_exchange_rate --> fct_orders
    stg_tpch_customer --> dim_customer
    stg_tpch_nation --> dim_customer
    stg_tpch_region --> dim_customer
    stg_tpch_orders --> dim_date
    customer --> customer_snapshot
```

## Models

**Staging (views)**

| Model | What it does |
|---|---|
| `stg_tpch_orders` | Renames order columns |
| `stg_tpch_line_items` | Renames line item columns and builds `order_item_key` |
| `stg_tpch_customer`, `stg_tpch_nation`, `stg_tpch_region` | Rename customer and geography columns |
| `stg_exchange_rate` | Flattens the raw JSON into one row per `rate_date` and `currency_code` |

**Marts**

| Model | Built as | What it does |
|---|---|---|
| `order_items` | table | Joins orders to line items and calculates the discount |
| `order_items_summary` | table | Totals sales and discounts per order |
| `fct_orders` | incremental | One row per order, with totals and the latest exchange rate |
| `dim_customer` | table | One row per customer, with nation and region |
| `dim_date` | table | Date attributes, currently one row per order. `order_quarter` is a fiscal quarter (April to March) |

**Snapshot:** `customer_snapshot` saves a new version of a customer when the address, phone or
market segment changes (SCD Type 2, `check` strategy).

**Macro:** `discounted_amount` in `macros/pricing.sql` multiplies price by discount and rounds the result.

## Tests

- **Sources:** keys are unique and not null, and every line item belongs to an order.
- **`fct_orders`:** `order_key` is unique, not null and exists in `stg_tpch_orders` (warning only);
  `status_code` is `P`, `O` or `F`.
- **`dim_customer` and `dim_date`:** keys are unique and not null.
- **Custom SQL tests:** no order dates in the future and no negative discounts.
- **Source freshness:** set on `orders`. It warns by design, because the sample data ends in 1998.

## Run locally

1. Install dbt:

   ```bash
   pip install dbt-snowflake
   ```

2. Add this profile to `~/.dbt/profiles.yml` (outside the repo):

   ```yaml
   elt_project:
     target: dev
     outputs:
       dev:
         type: snowflake
         account: <account>
         user: <user>
         password: <password>
         role: dbt_role1
         warehouse: dbt_wh1
         database: bt_db1
         schema: dbt_schema
         threads: 4
   ```

3. Build everything. `raw.exchange_rates` must exist first (see `snowflake_setup.sql` in the repo root).

   ```bash
   dbt deps
   dbt build
   ```

If you add or change columns in `fct_orders`, rebuild it with `dbt run --full-refresh -s fct_orders`.
