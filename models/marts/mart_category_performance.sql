with valid_orders as (

    select order_id, is_late, review_score
    from {{ ref('fct_orders') }}
    where order_status not in ('canceled', 'unavailable')

),

products as (

    select product_id, category
    from {{ ref('dim_products') }}

),

category_orders as (

    -- one row per category per order: 3 items of one category in one order count once
    select
        p.category,
        i.order_id,
        count(*)            as units,
        sum(i.item_price)   as items_revenue
    from {{ ref('stg_order_items') }} as i
    inner join products as p
        on i.product_id = p.product_id
    inner join valid_orders as o
        on i.order_id = o.order_id
    group by p.category, i.order_id

),

outcomes as (

    select
        co.*,
        o.is_late,
        o.review_score
    from category_orders as co
    inner join valid_orders as o
        on co.order_id = o.order_id

)

select
    category,
    count(*)                                                                    as order_count,
    sum(units)                                                                  as units_sold,
    sum(items_revenue)                                                          as items_revenue,
    round(sum(items_revenue) / sum(units), 2)                                   as avg_unit_price,
    count(is_late)                                                              as delivered_orders,
    round(1.0 * count(*) filter (where is_late) / nullif(count(is_late), 0), 4) as late_rate,
    count(review_score)                                                         as reviewed_orders,
    round(avg(review_score), 2)                                                 as avg_review_score,
    count(is_late) >= 30                                                        as has_enough_orders
from outcomes
group by category