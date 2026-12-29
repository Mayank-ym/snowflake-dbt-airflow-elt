select
*
from 
{{ref('fct_orders')}}
where date(order_date) > current_date()