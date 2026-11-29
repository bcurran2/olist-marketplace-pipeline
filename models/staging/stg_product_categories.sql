with official as (

    select
        product_category_name,
        product_category_name_english,
        'olist' as translation_source
    from {{ source('raw', 'product_category_name_translation') }}

),

supplement as (

    select
        product_category_name,
        product_category_name_english,
        'project' as translation_source
    from {{ ref('category_translation_supplement') }}

),

combined as (

    select * from official
    union all
    select * from supplement

)

select
    product_category_name           as category_name_pt,
    product_category_name_english   as category_name_en,
    translation_source
from combined