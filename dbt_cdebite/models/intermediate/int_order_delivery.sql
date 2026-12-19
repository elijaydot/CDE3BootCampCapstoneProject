-- Delivery timings per order, split into the three stages of an order's life:
--   dispatch wait  (placed    -> preparing)
--   preparation    (preparing -> picked up)
--   transit        (picked up -> delivered)
-- ASSUMPTION (see dbt_project.yml vars): an order is LATE when it is delivered
-- more than `late_threshold_min` minutes after it was placed.
-- For late orders the "primary delay driver" is the stage that overshot its own
-- benchmark by the most (dispatch: fixed benchmark, preparation: the restaurant's
-- average prep time, transit: fixed benchmark).
with timings as (
    select
        o.order_id,
        o.order_status,
        r.avg_prep_time_mins,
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
        {{ var('late_threshold_min') }}                             as late_threshold_min,
        coalesce(total_delivery_min > {{ var('late_threshold_min') }}, false) as is_late,
        wait_to_prepare_min - {{ var('benchmark_dispatch_wait_min') }}  as wait_excess,
        prep_min            - avg_prep_time_mins                        as prep_excess,
        transit_min         - {{ var('benchmark_transit_min') }}        as transit_excess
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
    case when is_late then
        case when prep_excess >= wait_excess and prep_excess >= transit_excess then 'restaurant_preparation'
             when transit_excess >= wait_excess                                 then 'courier_transit'
             else 'dispatch_wait' end
    end                                                             as primary_delay_driver
from flagged
