-- One row per courier shift: what it costs and how many orders it carried
select
    s.shift_id,
    s.courier_id,
    s.city,
    s.shift_start_utc::date                                                          as shift_date,
    s.shift_start_utc,
    s.shift_end_utc,
    datediff(minute, s.shift_start_utc, s.shift_end_utc) / 60.0                      as shift_hours,
    datediff(minute, s.shift_start_utc, s.shift_end_utc) / 60.0 * s.base_hourly_rate as base_pay,
    s.peak_bonus_per_order,
    coalesce(a.orders_in_shift, 0)                                                   as orders_in_shift
from {{ ref('stg_courier_shifts_incentives') }} as s
left join (
    select shift_id, count(*) as orders_in_shift
    from {{ ref('int_courier_shift_assignment') }}
    group by shift_id
) as a
    on a.shift_id = s.shift_id
