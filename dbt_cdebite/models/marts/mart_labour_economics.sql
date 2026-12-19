-- Is courier capacity matched to demand?  Grain: day x city.
-- All paid shift hours are compared with the orders actually delivered.
--   margin_before_courier_cost : order margin before any courier cost
--   margin_after_all_shift_pay : that margin minus EVERY shift paid (incl. idle ones)
with orders as (
    select
        f.order_date,
        r.city,
        count(*)                                                        as delivered_orders,
        sum(case when f.is_revenue_order then 1 else 0 end)             as revenue_orders,
        sum(case when f.is_revenue_order
                 then f.contribution_margin + f.courier_cost else 0 end) as margin_before_courier_cost
    from {{ ref('fct_orders') }} as f
    left join {{ ref('dim_restaurants') }} as r on r.restaurant_id = f.restaurant_id
    where f.order_status = 'delivered'
    group by 1, 2
),
shifts as (
    select
        city,
        shift_date,
        count(*)                                                        as shifts,
        sum(shift_hours)                                                as paid_hours,
        sum(base_pay)                                                   as shift_pay,
        sum(case when orders_in_shift = 0 then 1 else 0 end)            as empty_shifts,
        sum(case when orders_in_shift = 0 then base_pay else 0 end)     as idle_pay
    from {{ ref('int_shift_costs') }}
    group by 1, 2
),
joined as (
    select
        coalesce(o.city, s.city)                                        as city,
        coalesce(o.order_date, s.shift_date)                            as date_day,
        coalesce(o.delivered_orders, 0)                                 as delivered_orders,
        coalesce(o.revenue_orders, 0)                                   as revenue_orders,
        coalesce(o.margin_before_courier_cost, 0)                       as margin_before_courier_cost,
        coalesce(s.shifts, 0)                                           as shifts,
        coalesce(s.paid_hours, 0)                                       as paid_hours,
        coalesce(s.shift_pay, 0)                                        as shift_pay,
        coalesce(s.empty_shifts, 0)                                     as empty_shifts,
        coalesce(s.idle_pay, 0)                                         as idle_pay
    from orders as o
    full outer join shifts as s
        on s.city = o.city and s.shift_date = o.order_date
)
select
    *,
    round(delivered_orders / nullif(paid_hours, 0), 3)                  as orders_per_paid_hour,
    round(shift_pay / nullif(delivered_orders, 0), 2)                   as shift_pay_per_delivered_order,
    round(margin_before_courier_cost - shift_pay, 2)                    as margin_after_all_shift_pay
from joined
