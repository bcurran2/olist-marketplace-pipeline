with official as (

    select
        product_category_name,
        product_category_name_english
    from {{ source('raw', 'product_category_name_translation') }}

),

corrections as (

    select * from {{ ref('category_translation_corrections') }}

),

official_corrected as (

    -- swap in the corrected English name where Olist's is misspelled or mistranslated
    select
        o.product_category_name,
        coalesce(c.corrected_name_en, o.product_category_name_english)   as product_category_name_english,
        case
            when c.corrected_name_en is not null then 'olist_corrected'
            else 'olist'
        end                                                               as translation_source
    from official as o
    left join corrections as c
        on o.product_category_name_english = c.original_name_en

),

supplement as (

    select
        product_category_name,
        product_category_name_english,
        'project' as translation_source
    from {{ ref('category_translation_supplement') }}

),

combined as (

    select * from official_corrected
    union all
    select * from supplement

)

select
    product_category_name           as category_name_pt,
    product_category_name_english   as category_name_en,
    translation_source
from combined