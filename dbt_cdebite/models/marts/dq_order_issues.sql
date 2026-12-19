-- QUARANTINE VIEW: every order that breaks a business rule, one row per problem.
-- Orders stay in the warehouse (we never silently delete), but analysts can
-- filter them out or investigate using this table.
with o as (
    select * from {{ ref('fct_orders') }}
)

select order_id, 'total_amount_mismatch' as issue_type,
       cast(subtotal_amount + delivery_fee - discount_amount - total_amount as decimal(12,2)) as metric_value
from o
where abs(subtotal_amount + delivery_fee - discount_amount - total_amount) > 0.01

union all
select order_id, 'paid_amount_differs_from_total',
       cast(payment_variance as decimal(12,2))
from o
where is_paid and abs(payment_variance) > 0.01

union all
select order_id, 'timestamps_out_of_order', cast(null as decimal(12,2))
from o
where preparing_at < placed_at
   or picked_up_at < preparing_at
   or delivered_at < picked_up_at

union all
select order_id, 'delivered_but_not_paid', cast(null as decimal(12,2))
from o
where order_status = 'delivered' and not is_paid

union all
select order_id, 'cancelled_but_paid', cast(paid_amount as decimal(12,2))
from o
where order_status = 'cancelled' and is_paid

union all
select order_id, 'discount_differs_from_campaign_rule',
       cast(discount_variance as decimal(12,2))
from o
where discount_variance is not null and abs(discount_variance) > 0.01

union all
select order_id, 'courier_without_shift_coverage', cast(null as decimal(12,2))
from o
where courier_id is not null and not has_shift_coverage

union all
select order_id, 'refund_exceeds_order_value', cast(approved_refund_amount - total_amount as decimal(12,2))
from o
where approved_refund_amount > total_amount

union all
select order_id, 'missing_commission_contract', cast(null as decimal(12,2))
from o
where contract_id is null
