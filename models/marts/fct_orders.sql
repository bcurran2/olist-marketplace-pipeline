with orders as (

    select * from {{ ref('stg_orders') }}

),

customers as (

    select customer_id, customer_unique_id
    from {{ ref('stg_customers') }}

),

items as (

    -- total per order first, so the join below cannot multiply rows
    select
        order_id,
        count(*)            as item_count,
        sum(item_price)     as items_total,
        sum(freight_value)  as freight_total
    from {{ ref('stg_order_items') }}
    group by order_id

),

payments as (

    select
        order_id,
        count(*)            as payment_count,
        sum(payment_value)  as paid_total
    from {{ ref('stg_order_payments') }}
    group by order_id

),

reviews as (

    select order_id, review_score, reviews_for_order
    from {{ ref('int_order_reviews_latest') }}

),

joined as (

    select
        o.order_id,
        o.customer_id,
        c.customer_unique_id,
        o.order_status,
        o.purchased_at,
        cast(o.purchased_at as date)                                    as purchase_date,
        o.approved_at,
        o.shipped_to_carrier_at,
        o.delivered_at,
        o.estimated_delivery_date,
        coalesce(i.item_count, 0)                                       as item_count,
        coalesce(i.items_total, 0)                                      as items_total,
        coalesce(i.freight_total, 0)                                    as freight_total,
        coalesce(i.items_total, 0) + coalesce(i.freight_total, 0)       as order_total,
        coalesce(p.payment_count, 0)                                    as payment_count,
        coalesce(p.paid_total, 0)                                       as paid_total,
        r.review_score,
        coalesce(r.reviews_for_order, 0)                                as reviews_for_order
    from orders as o
    left join customers as c on o.customer_id = c.customer_id
    left join items     as i on o.order_id = i.order_id
    left join payments  as p on o.order_id = p.order_id
    left join reviews   as r on o.order_id = r.order_id

),

final as (

    select
        *,
        paid_total - order_total                                                as payment_difference,
        date_diff('day', purchased_at, delivered_at)                            as delivery_days,
        date_diff('day', estimated_delivery_date, cast(delivered_at as date))   as days_late,
        case
            when delivered_at is null then null
            else cast(delivered_at as date) > estimated_delivery_date
        end                                                                     as is_late,
        (order_status = 'delivered') <> (delivered_at is not null)              as has_status_date_conflict
    from joined

)

select * from final