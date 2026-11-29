with valid_orders as (

    select order_id, purchased_at, is_late, review_score
    from {{ ref('fct_orders') }}
    where order_status not in ('canceled', 'unavailable')

),

seller_orders as (

    -- one row per seller per order: 3 items from one seller in one order count once
    select
        i.seller_id,
        i.order_id,
        count(*)                as items,
        sum(i.item_price)       as items_revenue,
        sum(i.freight_value)    as freight_total
    from {{ ref('stg_order_items') }} as i
    inner join valid_orders as o
        on i.order_id = o.order_id
    group by i.seller_id, i.order_id

),

seller_order_outcomes as (

    select
        so.*,
        o.purchased_at,
        o.is_late,
        o.review_score
    from seller_orders as so
    inner join valid_orders as o
        on so.order_id = o.order_id

),

totals as (

    select
        seller_id,
        min(purchased_at)                   as first_sale_at,
        max(purchased_at)                   as last_sale_at,
        count(*)                            as order_count,
        sum(items)                          as item_count,
        sum(items_revenue)                  as items_revenue,
        sum(freight_total)                  as freight_total,
        count(is_late)                      as delivered_orders,
        count(*) filter (where is_late)     as late_orders,
        count(review_score)                 as reviewed_orders,
        round(avg(review_score), 2)         as avg_review_score
    from seller_order_outcomes
    group by seller_id

),

sellers as (

    select * from {{ ref('stg_sellers') }}

),

locations as (

    select * from {{ ref('int_zip_prefix_locations') }}

)

select
    s.seller_id,
    s.zip_code_prefix,
    coalesce(s.city, l.city)                                            as city,
    s.state,
    l.latitude,
    l.longitude,
    t.first_sale_at,
    t.last_sale_at,
    coalesce(t.order_count, 0)                                          as order_count,
    coalesce(t.item_count, 0)                                           as item_count,
    coalesce(t.items_revenue, 0)                                        as items_revenue,
    coalesce(t.freight_total, 0)                                        as freight_total,
    coalesce(t.delivered_orders, 0)                                     as delivered_orders,
    coalesce(t.late_orders, 0)                                          as late_orders,
    round(1.0 * t.late_orders / nullif(t.delivered_orders, 0), 4)       as late_rate,
    coalesce(t.reviewed_orders, 0)                                      as reviewed_orders,
    t.avg_review_score,
    coalesce(t.delivered_orders, 0) >= 30                               as has_enough_orders
from sellers as s
left join totals as t
    on s.seller_id = t.seller_id
left join locations as l
    on s.zip_code_prefix = l.zip_code_prefix