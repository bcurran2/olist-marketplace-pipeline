-- Returns a row (and fails) if category revenue doesn't add up to total item revenue
-- from valid orders. Catches joins that drop or duplicate items.
with category_total as (

    select sum(items_revenue) as total
    from {{ ref('mart_category_performance') }}

),

item_total as (

    select sum(i.item_price) as total
    from {{ ref('stg_order_items') }} as i
    inner join {{ ref('fct_orders') }} as o
        on i.order_id = o.order_id
    where o.order_status not in ('canceled', 'unavailable')

)

select
    c.total as category_total,
    i.total as item_total
from category_total as c
cross join item_total as i
where c.total <> i.total