{{ config(severity='warn') }}

-- every order should have at least one payment
select
    order_id,
    order_status,
    order_total
from {{ ref('fct_orders') }}
where payment_count = 0