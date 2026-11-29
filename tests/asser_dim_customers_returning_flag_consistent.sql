-- Returns rows (and fails) where the returning flag disagrees with the number of shopping days.
select
    customer_unique_id,
    purchase_days,
    is_returning_customer
from {{ ref('dim_customers') }}
where is_returning_customer <> (purchase_days > 1)