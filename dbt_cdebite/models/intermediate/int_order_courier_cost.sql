-- Courier cost per order = shift base pay shared across the shift's orders
--                          + the peak bonus if the order was placed in a peak hour
with orders as (
    select order_id, placed_at
    from {{ ref('stg_orders') }}
    where courier_id is not null
),
costed as (
    select
        o.order_id,
        a.shift_id,
        (a.shift_id is not null)                                    as has_shift_coverage,
        case when sc.orders_in_shift > 0
             then sc.base_pay / sc.orders_in_shift end              as allocated_base_pay,
        case when {{ is_peak_hour('o.placed_at') }}
             then sc.peak_bonus_per_order else 0 end                as peak_bonus
    from orders as o
    left join {{ ref('int_courier_shift_assignment') }} as a on a.order_id = o.order_id
    left join {{ ref('int_shift_costs') }}              as sc on sc.shift_id = a.shift_id
)
select
    order_id,
    shift_id,
    has_shift_coverage,
    round(allocated_base_pay, 2)                                    as allocated_base_pay,
    peak_bonus,
    round(coalesce(allocated_base_pay, 0) + coalesce(peak_bonus, 0), 2) as courier_cost
from costed
