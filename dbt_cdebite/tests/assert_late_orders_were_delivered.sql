-- LOGIC TEST: an order can only be 'late' if it was actually delivered.
select order_id
from {{ ref('fct_orders') }}
where is_late and delivered_at is null
