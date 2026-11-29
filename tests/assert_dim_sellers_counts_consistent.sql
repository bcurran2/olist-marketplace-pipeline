-- Returns rows (and fails) where seller counts don't nest: late <= delivered <= orders.
select
    seller_id,
    order_count,
    delivered_orders,
    late_orders
from {{ ref('dim_sellers') }}
where late_orders > delivered_orders
   or delivered_orders > order_count