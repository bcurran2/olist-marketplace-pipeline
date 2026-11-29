{{ config(severity='warn') }}

-- orders with no items are expected only when canceled or unavailable
select
    order_id,
    order_status,
    paid_total
from {{ ref('fct_orders') }}
where item_count = 0
  and order_status not in ('canceled', 'unavailable')