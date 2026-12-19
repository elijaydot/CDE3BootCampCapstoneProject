-- Grain: one row per order. Everything about an order lives here:
-- money, payments, refunds, commission, courier cost, delivery timings, margin.
-- ASSUMPTION: contribution margin =
--     commission (rate x food subtotal) + delivery fee - discount
--     - approved refunds - courier cost          (delivered + paid orders only)
with base as (
    select
        o.order_id,
        o.user_id,
        o.restaurant_id,
        o.courier_id,
        o.placed_at::date                                            as order_date,
        o.promo_code,
        o.order_status,
        o.placed_at,
        o.preparing_at,
        o.picked_up_at,
        o.delivered_at,
        o.cancelled_at,
        o.updated_at,
        o.subtotal_amount,
        o.delivery_fee,
        o.discount_amount,
        o.total_amount,

        coalesce(p.payment_attempts, 0)                              as payment_attempts,
        coalesce(p.failed_attempts, 0)                               as failed_payment_attempts,
        coalesce(p.is_paid, false)                                   as is_paid,
        coalesce(p.paid_amount, 0)                                   as paid_amount,
        p.payment_method,
        round(coalesce(p.paid_amount, 0) - o.total_amount, 2)        as payment_variance,

        coalesce(rf.refund_tickets, 0)                               as refund_tickets,
        coalesce(rf.approved_refund_amount, 0)                       as approved_refund_amount,
        coalesce(rf.pending_refund_amount, 0)                        as pending_refund_amount,

        k.contract_id,
        k.commission_rate,
        round(o.subtotal_amount * coalesce(k.commission_rate, 0), 2) as commission_amount,

        case pr.discount_type
            when 'percentage'   then round(o.subtotal_amount * pr.discount_value / 100, 2)
            when 'fixed_amount' then pr.discount_value
        end                                                          as expected_discount_amount,

        d.avg_prep_time_mins,
        d.wait_to_prepare_min,
        d.prep_min,
        d.transit_min,
        d.total_delivery_min,
        d.is_late,
        d.is_peak_hour,
        d.cancel_stage,
        d.primary_delay_driver,

        cc.shift_id,
        coalesce(cc.has_shift_coverage, false)                       as has_shift_coverage,
        coalesce(cc.courier_cost, 0)                                 as courier_cost
    from {{ ref('stg_orders') }} as o
    left join {{ ref('int_order_payments') }}      as p  on p.order_id  = o.order_id
    left join {{ ref('int_order_refunds') }}       as rf on rf.order_id = o.order_id
    left join {{ ref('int_order_contract') }}      as k  on k.order_id  = o.order_id
    left join {{ ref('int_order_delivery') }}      as d  on d.order_id  = o.order_id
    left join {{ ref('int_order_courier_cost') }}  as cc on cc.order_id = o.order_id
    left join {{ ref('stg_marketing_campaigns_promos') }} as pr on pr.promo_code = o.promo_code
)
select
    *,
    round(discount_amount - expected_discount_amount, 2)             as discount_variance,
    (order_status = 'delivered' and is_paid)                         as is_revenue_order,
    case when order_status = 'delivered' and is_paid then
        round(commission_amount + delivery_fee - discount_amount
              - approved_refund_amount - courier_cost, 2)
    end                                                              as contribution_margin
from base
