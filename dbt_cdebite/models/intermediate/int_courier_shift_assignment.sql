-- Which courier shift was each order delivered in? (match on courier + time)
with orders as (
    select order_id, courier_id, coalesce(picked_up_at, preparing_at, placed_at) as work_at
    from {{ ref('stg_orders') }}
    where courier_id is not null
),
matched as (
    select
        o.order_id,
        s.shift_id,
        row_number() over (partition by o.order_id order by s.shift_start_utc desc) as _rn
    from orders as o
    join {{ ref('stg_courier_shifts_incentives') }} as s
        on  s.courier_id = o.courier_id
        and o.work_at >= s.shift_start_utc
        and o.work_at <  s.shift_end_utc
)
select order_id, shift_id
from matched
where _rn = 1
