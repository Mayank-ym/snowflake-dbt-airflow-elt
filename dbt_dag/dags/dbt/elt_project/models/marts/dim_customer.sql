select
    customer_key,
    customer.nation_key as nation_key,
    nation.region_key as region_key,
    customer_name,
    nation_name,
    region_name
from 
{{ ref ('stg_tpch_customer')}} as customer
left join {{ ref ('stg_tpch_nation')}} as nation
on customer.nation_key = nation.nation_key
left join {{ ref ('stg_tpch_region') }} as region 
on nation.region_key = region.region_key