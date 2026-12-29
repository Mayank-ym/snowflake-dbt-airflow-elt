# dbt_dag: Airflow project

An [Astro CLI](https://www.astronomer.io/docs/astro/cli/overview) project with two DAGs, both in
`dags/dbt_dag.py`.

| DAG | Schedule | What it does |
|---|---|---|
| `exchange_rates_dag` | `@daily` | Gets USD exchange rates from the API and merges them into `bt_db1.raw.exchange_rates` |
| `dbt_dag` | When the `raw_exchange_rates` Asset updates | Runs the dbt models, snapshot and tests with [Cosmos](https://astronomer.github.io/astronomer-cosmos/) |

The `load` task updates the Asset when it succeeds, and that starts `dbt_dag`.

dbt is installed in its own virtualenv (see `Dockerfile`), so its dependencies don't clash with Airflow's.

## Run locally

1. Create a `.env` file in this folder with your API key. Git ignores it, so never upload it by hand.

   ```
   AIRFLOW_VAR_EXCHANGE_RATE_API_KEY=<your_api_key>
   ```

2. Start Airflow, then open http://localhost:8080:

   ```bash
   astro dev start
   ```

3. Under **Admin → Connections**, add the Snowflake connection:

   | Field | Value |
   |---|---|
   | Conn Id | `snowflake_conn` |
   | Conn Type | `Snowflake` |
   | Login / Password | your Snowflake user and password |
   | Schema | `dbt_schema` |
   | Extra | `{"account": "<account>", "warehouse": "dbt_wh1", "database": "bt_db1", "role": "dbt_role1"}` |

4. Unpause both DAGs and trigger `exchange_rates_dag`.

After changing `Dockerfile`, `requirements.txt` or `.env`, run `astro dev restart`.

## Keep the dbt copy in sync

Airflow runs the copy in `dags/dbt/elt_project`. After changing `../elt_project`, run this from `dbt_dag/`:

```bash
rsync -a --delete --exclude target --exclude logs --exclude dbt_packages \
  ../elt_project/ dags/dbt/elt_project/
```
