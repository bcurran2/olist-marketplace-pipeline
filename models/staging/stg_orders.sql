with source as (

    select * from {{ source('raw', 'orders') }}

),

renamed as (

    select
        order_id,
        customer_id,
        order_status,
        cast(order_purchase_timestamp as timestamp)                         as purchased_at,
        cast(nullif(order_approved_at, '') as timestamp)                    as approved_at,
        cast(nullif(order_delivered_carrier_date, '') as timestamp)         as shipped_to_carrier_at,
        cast(nullif(order_delivered_customer_date, '') as timestamp)        as delivered_at,
        cast(cast(nullif(order_estimated_delivery_date, '') as timestamp) as date) as estimated_delivery_date
    from source

)

select * from renamed
