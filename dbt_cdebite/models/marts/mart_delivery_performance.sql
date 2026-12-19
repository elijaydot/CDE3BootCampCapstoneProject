-- Pain point 2: "Why are deliveries late or cancelled?"
-- Grain: day x city x cuisine x peak-hour flag.
select
    f.order_date,
    r.city,
    r.cuisine_type,
    f.is_peak_hour,
    count(*)                                                                        as orders_placed,
    sum(case when f.order_status = 'delivered' then 1 else 0 end)                   as orders_delivered,
    sum(case when f.order_status = 'cancelled' then 1 else 0 end)                   as orders_cancelled,
    sum(case when f.is_late then 1 else 0 end)                                      as orders_late,
    round(sum(case when f.is_late then 1 else 0 end)::decimal(12,4)
          / nullif(sum(case when f.order_status = 'delivered' then 1 else 0 end), 0), 4)  as late_rate,
    round(sum(case when f.order_status = 'cancelled' then 1 else 0 end)::decimal(12,4)
          / nullif(count(*), 0), 4)                                                 as cancel_rate,
    round(avg(f.wait_to_prepare_min::decimal(10,2)), 2)                             as avg_dispatch_wait_min,
    round(avg(f.prep_min::decimal(10,2)), 2)                                        as avg_prep_min,
    round(avg(f.transit_min::decimal(10,2)), 2)                                     as avg_transit_min,
    round(avg(f.total_delivery_min::decimal(10,2)), 2)                              as avg_total_delivery_min,
    sum(case when f.primary_delay_driver = 'restaurant_preparation' then 1 else 0 end) as late_due_to_restaurant,
    sum(case when f.primary_delay_driver = 'courier_transit'        then 1 else 0 end) as late_due_to_courier_transit,
    sum(case when f.primary_delay_driver = 'dispatch_wait'          then 1 else 0 end) as late_due_to_dispatch_wait,
    sum(case when f.cancel_stage = 'before_preparation' then 1 else 0 end)          as cancelled_before_preparation,
    sum(case when f.cancel_stage = 'during_preparation' then 1 else 0 end)          as cancelled_during_preparation,
    sum(case when f.cancel_stage = 'after_pickup'       then 1 else 0 end)          as cancelled_after_pickup,
    sum(case when f.courier_id is not null and not f.has_shift_coverage then 1 else 0 end) as orders_without_shift_coverage
from {{ ref('fct_orders') }} as f
left join {{ ref('dim_restaurants') }} as r on r.restaurant_id = f.restaurant_id
group by 1, 2, 3, 4
