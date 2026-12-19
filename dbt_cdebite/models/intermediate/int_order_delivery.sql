-- Delivery timings per order, split into the three stages of an order's life:
--   dispatch wait  (placed    -> preparing)
--   preparation    (preparing -> picked up)
--   transit        (picked up -> delivered)
-- ASSUMPTION: an order is LATE when placed->delivered exceeds the restaurant's
-- average prep time + 30 minutes.
with timings as (
    select
        o.order_id,
        o.order_status,
        r.avg_prep_time_mins,
        r.avg_prep_time_mins + 30                                   as late_threshold_min,
        datediff(minute, o.placed_at,    o.preparing_at)            as wait_to_prepare_min,
        datediff(minute, o.preparing_at, o.picked_up_at)            as prep_min,
        datediff(minute, o.picked_up_at, o.delivered_at)            as transit_min,
        datediff(minute, o.placed_at,    o.delivered_at)            as total_delivery_min,
        {{ is_peak_hour('o.placed_at') }}                           as is_peak_hour,
        o.preparing_at,
        o.picked_up_at
    from {{ ref('stg_orders') }} as o
    left join {{ ref('stg_restaurants') }} as r on r.restaurant_id = o.restaurant_id
),
flagged as (
    select
        *,
        coalesce(total_delivery_min > late_threshold_min, false)    as is_late
    from timings
)
select
    order_id,
    avg_prep_time_mins,
    late_threshold_min,
    wait_to_prepare_min,
    prep_min,
    transit_min,
    total_delivery_min,
    is_late,
    is_peak_hour,
    case when order_status = 'cancelled' then
        case when preparing_at is null then 'before_preparation'
             when picked_up_at is null then 'during_preparation'
             else 'after_pickup' end
    end                                                             as cancel_stage,
    -- for late orders: which stage took the longest?
    case when is_late then
        case when prep_min >= wait_to_prepare_min and prep_min >= transit_min then 'restaurant_preparation'
             when transit_min >= wait_to_prepare_min                           then 'courier_transit'
             else 'dispatch_wait' end
    end                                                             as primary_delay_driver
from flagged
