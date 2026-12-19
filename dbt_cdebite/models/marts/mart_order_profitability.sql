-- Pain point 1: "What did each order really earn us?"
-- Grain: one row per order, with the full margin build-up laid out.
select
    f.order_id,
    f.order_date,
    date_trunc('month', f.order_date)::date                         as order_month,
    r.restaurant_name,
    r.cuisine_type,
    r.city,
    f.order_status,
    f.is_revenue_order,
    f.promo_code,
    f.payment_method,
    f.payment_attempts,
    f.subtotal_amount,
    f.delivery_fee,
    f.discount_amount,
    f.commission_rate,
    f.commission_amount,
    f.approved_refund_amount,
    f.courier_cost,
    f.has_shift_coverage,
    f.contribution_margin,
    round(f.contribution_margin / nullif(f.subtotal_amount, 0), 4)  as margin_pct_of_subtotal
from {{ ref('fct_orders') }} as f
left join {{ ref('dim_restaurants') }} as r on r.restaurant_id = f.restaurant_id
