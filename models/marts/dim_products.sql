with products as (

    select * from {{ ref('stg_products') }}

),

categories as (

    select * from {{ ref('stg_product_categories') }}

),

valid_orders as (

    select order_id
    from {{ ref('fct_orders') }}
    where order_status not in ('canceled', 'unavailable')

),

sales as (

    select
        i.product_id,
        count(distinct i.order_id)  as order_count,
        count(*)                    as units_sold,
        sum(i.item_price)           as items_revenue
    from {{ ref('stg_order_items') }} as i
    inner join valid_orders as o
        on i.order_id = o.order_id
    group by i.product_id

)

select
    p.product_id,
    p.category_name_pt,
    coalesce(c.category_name_en, 'uncategorized')       as category,
    p.photo_count,
    p.weight_g,
    p.length_cm,
    p.height_cm,
    p.width_cm,
    p.length_cm * p.height_cm * p.width_cm              as volume_cm3,
    coalesce(s.order_count, 0)                          as order_count,
    coalesce(s.units_sold, 0)                           as units_sold,
    coalesce(s.items_revenue, 0)                        as items_revenue
from products as p
left join categories as c
    on p.category_name_pt = c.category_name_pt
left join sales as s
    on p.product_id = s.product_id