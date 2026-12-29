import os
from datetime import datetime, timedelta
from pathlib import Path
import requests
from airflow.sdk import dag, task, Variable, Asset
from airflow.providers.snowflake.hooks.snowflake import SnowflakeHook
import json

from cosmos import DbtDag, ProjectConfig, ProfileConfig, ExecutionConfig
from cosmos.profiles import SnowflakeUserPasswordProfileMapping

AIRFLOW_HOME = os.environ.get("AIRFLOW_HOME", "/usr/local/airflow")
# Resolve relative to this file: on Airflow 3 the DAG bundle path differs
# between parsing and task execution, so an absolute path breaks.
DBT_PROJECT_PATH = (Path(__file__).parent / "dbt" / "elt_project").absolute().as_posix()

exchange_rates_asset = Asset("raw_exchange_rates")

profile_config = ProfileConfig(
    profile_name="elt_project",
    target_name="dev",
    profile_mapping=SnowflakeUserPasswordProfileMapping(
        conn_id="snowflake_conn",
        profile_args={"database": "bt_db1", "schema": "dbt_schema"},
    ),
)

def notify_failure(context):
    ti = context["task_instance"]
    print(f"Failed: dag = {ti.dag_id} task = {ti.task_id} try = {ti.try_number}")
    print(f"Exception: {context.get('exception')}")


dbt_snowflake_dag = DbtDag(
    project_config=ProjectConfig(dbt_project_path=DBT_PROJECT_PATH),
    operator_args={"install_deps": True},
    profile_config=profile_config,
    execution_config=ExecutionConfig(
        dbt_executable_path=f"{AIRFLOW_HOME}/dbt_venv/bin/dbt",
    ),
    schedule=[exchange_rates_asset],
    start_date=datetime(2026, 12, 5),
    catchup=False,
    dag_id="dbt_dag",

    default_args = 
    {   "retries": 2,
        "retry_delay": timedelta(minutes = 2),
        "on_failure_callback": notify_failure,
    },
)

@dag(
    dag_id = 'exchange_rates_dag',
    schedule = "@daily",
    start_date = datetime(2026, 12, 5),
    catchup = False,
    default_args = {"retries":2, "retry_delay": timedelta(minutes =2)},
    tags = ["ingestion"],
)
def exchange_rates_dag():

    @task
    def extract():
        api_key = Variable.get("exchange_rate_api_key")
        url = f"https://v6.exchangerate-api.com/v6/{api_key}/latest/USD"

        response = requests.get(url, timeout=30)
        response.raise_for_status()  # fail the task on 4xx/5xx instead of passing bad JSON on

        data = response.json()
        if data.get("result") != "success":
            raise ValueError(f"API error: {data.get('error-type')}")
        return data

    @task(outlets = [exchange_rates_asset])
    def load(data):
        hook = SnowflakeHook(snowflake_conn_id = 'snowflake_conn')
        print(data["result"])

        sql = """
            merge into bt_db1.raw.exchange_rates as t
            using (select parse_json(%s) as payload, %s as rate_date) as s
            on t.rate_date = s.rate_date
            when matched then
                update set payload = s.payload, loaded_at = sysdate()
            when not matched then
                insert (payload, rate_date) values (s.payload, s.rate_date)
        """
        payload = json.dumps(data)
        rate_date = datetime.fromtimestamp(data["time_last_update_unix"]).date()
        hook.run(sql, parameters = (payload, rate_date))
        
    data = extract()
    load(data)

exchange_rates_dag()