-- Snowflake setup for this project. Saved 2026-12-29.

-- 1. Warehouse, database, role and grants
use role accountadmin;

create warehouse if not exists dbt_wh1 with warehouse_size = 'x-small';
create database if not exists bt_db1;
create role if not exists dbt_role1;

show grants on warehouse dbt_wh1;
grant usage on warehouse dbt_wh1 to role dbt_role1;

show grants on database bt_db1;
grant all on database bt_db1 to role dbt_role1;

grant role dbt_role1 to user <your_user>;

-- 2. Schema (fails if it already exists)
use role dbt_role1;

create schema bt_db1.dbt_schema;

-- 3. Account identifier, for the dbt and Airflow connections
select current_account();
select current_organization_name() || '-' || current_account_name();

-- 4. Customer table
-- WARNING: "create or replace" drops the existing table and its data
create or replace table bt_db1.dbt_schema.customer as
select * from snowflake_sample_data.tpch_sf1.customer;

-- 5. Raw exchange rates, loaded by exchange_rates_dag
create schema if not exists bt_db1.raw;

-- WARNING: "create or replace" drops the existing table and its data
create or replace table bt_db1.raw.exchange_rates(
    payload variant,
    rate_date date,
    loaded_at timestamp_ntz default sysdate()
);

-- 6. Check: row_count should be 1 for each rate_date
select rate_date, count(*) as row_count, max(loaded_at) as last_loaded
from bt_db1.raw.exchange_rates
group by rate_date
order by rate_date;
