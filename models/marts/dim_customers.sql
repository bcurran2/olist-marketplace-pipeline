with valid_orders as (

    select *
    from {{ ref('fct_orders') }}
    where order_status not in ('canceled', 'unavailable')

),

customers as (

    select customer_id, zip_code_prefix, city, state
    from {{ ref('stg_customers') }}

),

visits as (

    -- dense_rank gives orders on the same day the same number: one shopping trip
    select
        customer_unique_id,
        purchase_date,
        dense_rank() over (
            partition by customer_unique_id
            order by purchase_date
        ) as visit_number
    from valid_orders

),

first_return as (

    select
        customer_unique_id,
        min(purchase_date) as first_return_date
    from visits
    where visit_number = 2
    group by customer_unique_id

),

latest_location as (

    -- people move; use the address on their most recent order
    select
        o.customer_unique_id,
        c.zip_code_prefix,
        c.city,
        c.state
    from valid_orders as o
    inner join customers as c
        on o.customer_id = c.customer_id
    qualify row_number() over (
        partition by o.customer_unique_id
        order by o.purchased_at desc, o.order_id desc
    ) = 1

),

totals as (

    select
        customer_unique_id,
        min(purchased_at)               as first_order_at,
        max(purchased_at)               as last_order_at,
        count(*)                        as order_count,
        count(distinct purchase_date)   as purchase_days,
        sum(order_total)                as lifetime_order_total,
        sum(paid_total)                 as lifetime_paid_total,
        round(avg(review_score), 2)     as avg_review_score
    from valid_orders
    group by customer_unique_id

)

select
    t.customer_unique_id,
    l.zip_code_prefix,
    l.city,
    l.state,
    t.first_order_at,
    t.last_order_at,
    t.order_count,
    t.purchase_days,
    t.lifetime_order_total,
    t.lifetime_paid_total,
    t.avg_review_score,
    r.first_return_date,
    date_diff('day', cast(t.first_order_at as date), r.first_return_date)  as days_to_first_return,
    r.first_return_date is not null                                         as is_returning_customer
from totals as t
inner join latest_location as l
    on t.customer_unique_id = l.customer_unique_id
left join first_return as r
    on t.customer_unique_id = r.customer_unique_id