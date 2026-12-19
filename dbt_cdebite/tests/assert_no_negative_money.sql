{{ config(severity='warn') }}
-- SOURCE-DATA CHECK (warning): money columns should never be negative.
select order_id
from {{ ref('stg_orders') }}
where subtotal_amount < 0 or delivery_fee < 0 or discount_amount < 0 or total_amount < 0
