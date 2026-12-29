select
    order_key,
    customer_key,
    order_date,
    CASE 
        WHEN dayofweekiso(order_date) = '1' THEN 'Monday'
        WHEN dayofweekiso(order_date) = '2' THEN 'Tuesday'
        WHEN dayofweekiso(order_date) = '3' THEN 'Wednesday'
        WHEN dayofweekiso(order_date) = '4' THEN 'Thursday'
        WHEN dayofweekiso(order_date) = '5' THEN 'Friday'
        WHEN dayofweekiso(order_date) = '6' THEN 'Saturday'
        WHEN dayofweekiso(order_date) = '7' THEN 'Sunday'
    END as day_name,
    CASE 
        WHEN DAYOFWEEKISO(order_date) IN ('6', '7') THEN true
        ELSE false
    END AS is_weekend,
    month(order_date) as order_month,
    CASE
        WHEN month(order_date) IN ('1', '2', '3') THEN '4'
        WHEN month(order_date) IN ('4', '5', '6') THEN '1'
        WHEN month(order_date) IN ('7', '8', '9') THEN '2'
        WHEN month(order_date) IN ('10', '11', '12') THEN '3'
    END as order_quarter,
    year(order_date) as order_year
from 
{{ref ('stg_tpch_orders') }} as orders 