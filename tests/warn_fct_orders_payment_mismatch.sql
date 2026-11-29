{{ config(severity='warn') }}

-- paid amount differs from items + freight by more than 1 centavo (1-centavo gaps are rounding)
select
    order_id,
    order_status,
    order_total,
    paid_total,
    payment_difference
from {{ ref('fct_orders') }}
where item_count > 0
  and payment_count > 0
  and abs(payment_difference) > 0.01