-- Returns a row (and fails) if fct_orders gained or lost orders compared to stg_orders.
with counts as (

    select
        (select count(*) from {{ ref('fct_orders') }}) as fct_orders_rows,
        (select count(*) from {{ ref('stg_orders') }}) as stg_orders_rows

)

select *
from counts
where fct_orders_rows <> stg_orders_rows