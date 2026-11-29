-- every correction must match a real Olist name; otherwise it is silently doing nothing
select c.original_name_en
from {{ ref('category_translation_corrections') }} as c
left join {{ source('raw', 'product_category_name_translation') }} as t
    on c.original_name_en = t.product_category_name_english
where t.product_category_name_english is null