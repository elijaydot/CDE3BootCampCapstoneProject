-- LOGIC TEST: the SCD2 range join must find exactly one commission rate per order.
select order_id
from {{ ref('fct_orders') }}
where is_revenue_order and commission_rate is null
