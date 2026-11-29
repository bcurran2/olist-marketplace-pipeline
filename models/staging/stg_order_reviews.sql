with source as (

    select * from {{ source('raw', 'order_reviews') }}

),

renamed as (

    select
        review_id || '-' || order_id                              as review_order_key,
        review_id,
        order_id,
        cast(review_score as integer)                             as review_score,
        nullif(trim(review_comment_title), '')                    as review_title,
        nullif(trim(review_comment_message), '')                  as review_message,
        cast(cast(review_creation_date as timestamp) as date)     as review_created_date,
        cast(review_answer_timestamp as timestamp)                as review_answered_at
    from source

)

select * from renamed