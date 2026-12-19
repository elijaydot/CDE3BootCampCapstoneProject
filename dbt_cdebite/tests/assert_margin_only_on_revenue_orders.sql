-- LOGIC TEST: contribution margin must exist for delivered+paid orders and ONLY for them.
select order_id
from {{ ref('fct_orders') }}
where (contribution_margin is not null) <> is_revenue_order
