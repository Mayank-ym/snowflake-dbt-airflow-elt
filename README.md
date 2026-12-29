# Snowflake + dbt + Airflow ELT pipeline

An ELT pipeline that loads daily exchange rates from a REST API into Snowflake, then builds an
orders data model with dbt. Airflow runs both parts: when new rates land, the dbt run starts by itself.

## Architecture

```mermaid
flowchart LR
    API[Exchange rate API] --> E[exchange_rates_dag<br/>extract, then load]
    E -->|MERGE| RAW[(raw.exchange_rates)]
    E -.->|Airflow Asset triggers| D[dbt_dag<br/>Cosmos]
    TPCH[(TPC-H sample data)] --> STG
    RAW --> STG[staging views]
    D -.->|runs| STG
    STG --> MARTS[marts tables]
```

## Tech stack

| Tool | Used for |
|---|---|
| Snowflake | Storage and compute |
| dbt | Transformations, tests and snapshots |
| Apache Airflow 3 (Astro Runtime) | Scheduling and orchestration |
| Astronomer Cosmos | Turns dbt models and tests into Airflow tasks |
| Docker | Local development |

## Design choices

- **Asset-based scheduling.** `exchange_rates_dag` runs daily and updates an Airflow Asset.
  `dbt_dag` is scheduled on that Asset, so ingestion and transformation stay separate.
- **Idempotent load.** The load uses `MERGE` on `rate_date`, so a re-run updates that day's row
  instead of adding a duplicate.
- **Raw JSON kept as is.** The API response is stored in a `VARIANT` column and flattened later in dbt.
- **Incremental fact table.** `fct_orders` only processes orders from the latest loaded date onwards.
- **History tracking.** `customer_snapshot` keeps old versions of customer records (SCD Type 2).
- **Retries.** Tasks retry twice, two minutes apart. `dbt_dag` also logs details when a task fails.

## Repository layout

```
├── snowflake_setup.sql   # warehouse, database, role, schemas and raw table
├── elt_project/          # dbt project: models, tests, macros, snapshot
├── dbt_dag/              # Airflow project (Astro CLI)
│   └── dags/
│       ├── dbt_dag.py        # both DAGs
│       └── dbt/elt_project/  # copy of the dbt project that Airflow runs
└── .devcontainer/        # VS Code dev container
```

More detail: [dbt project](elt_project/README.md) · [Airflow project](dbt_dag/README.md)

## Getting started

You need Docker, the [Astro CLI](https://www.astronomer.io/docs/astro/cli/install-cli), a Snowflake
account with the `SNOWFLAKE_SAMPLE_DATA` share, and an API key from
[ExchangeRate-API](https://www.exchangerate-api.com).

1. **Set up Snowflake.** Replace `<your_user>` in `snowflake_setup.sql`, then run it in a worksheet.
   It is meant for first-time setup: its `create or replace table` statements delete existing data.
2. **Start Airflow** and add the connection and API key, as described in
   [dbt_dag/README.md](dbt_dag/README.md).
3. **Run it.** Unpause both DAGs, then trigger `exchange_rates_dag`. `dbt_dag` starts when it finishes.
