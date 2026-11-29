with reviews as (

    select * from {{ ref('stg_order_reviews') }}

),

latest as (

    select
        *,
        count(*) over (partition by order_id) as reviews_for_order
    from reviews
    qualify row_number() over (
        partition by order_id
        order by review_answered_at desc, review_id desc
    ) = 1

)

select
    order_id,
    review_id,
    review_score,
    review_title,
    review_message,
    review_created_date,
    review_answered_at,
    reviews_for_order
from latest