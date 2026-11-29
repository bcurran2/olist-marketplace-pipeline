{{ config(severity='warn') }}

-- status says delivered but no delivery date, or a delivery date but status is not delivered
select
    order_id,
    order_status,
    delivered_at
from {{ ref('fct_orders') }}
where has_status_date_conflict