-- One row per (rate_date, currency_code).
-- Raw table has 1 row per API load, with all rates packed in a VARIANT (JSON).

with source as (

    select * from {{ source('raw', 'exchange_rates') }}

),

flattened as (

    select
        s.rate_date,
        s.payload:base_code::string        as base_currency,   -- 'USD'
        f.key::string                      as currency_code,   -- 'EUR', 'INR', ...
        f.value::number(18, 6)             as rate_per_usd,    -- 1 USD = X of this currency
        s.loaded_at
    from source as s,
    lateral flatten(input => s.payload:conversion_rates) as f

)

select *
from flattened
-- the load is not idempotent yet: keep only the newest load per day + currency
qualify row_number() over (
    partition by rate_date, currency_code
    order by loaded_at desc
) = 1
