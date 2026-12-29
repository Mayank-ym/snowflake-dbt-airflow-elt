{{
    config(
        materialized = 'incremental',
        unique_key = 'order_key'
    )
}}

with latest_rates as (

    -- TPCH orders are 1992-1998 but our rates start in 2026,
    -- so we use the most recent rate instead of joining on order_date.
    select
        currency_code,
        rate_per_usd,
        rate_date
    from {{ ref('stg_exchange_rate') }}
    qualify rate_date = max(rate_date) over ()

)

select
    orders.*,
    order_item_summary.gross_item_sales_amount,
    order_item_summary.item_discount_amount,
    (gross_item_sales_amount) - abs(item_discount_amount) as final_amount,

    -- currency conversion (TPCH amounts are treated as USD)
    'USD'                                               as order_currency,
    rates.rate_date                                     as fx_rate_date,
    rates.rate_per_usd                                  as fx_rate,
    ((gross_item_sales_amount) - abs(item_discount_amount))
        / rates.rate_per_usd                            as final_amount_usd

from
    {{ref('stg_tpch_orders')}} as orders
join
    {{ref('order_items_summary')}} as order_item_summary
        on orders.order_key = order_item_summary.order_key
left join
    latest_rates as rates
        on rates.currency_code = 'USD'

{% if is_incremental() %}
where orders.order_date >= (select max(order_date) from {{this}})
{% endif %}
