-- LOGIC TEST: re-add the margin build-up and compare with the stored margin.
select order_id, contribution_margin
from {{ ref('fct_orders') }}
where is_revenue_order
  and abs(
        contribution_margin
        - (commission_amount + delivery_fee - discount_amount
           - approved_refund_amount - courier_cost)
      ) > 0.01
