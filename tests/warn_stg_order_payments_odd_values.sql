{{ config(severity='warn') }}

-- one row per issue, so a payment with two issues appears twice
select order_payment_key, 'zero_value' as issue
from {{ ref('stg_order_payments') }}
where payment_value = 0

union all

select order_payment_key, 'zero_installments' as issue
from {{ ref('stg_order_payments') }}
where installments = 0

union all

select order_payment_key, 'not_defined_type' as issue
from {{ ref('stg_order_payments') }}
where payment_type = 'not_defined'