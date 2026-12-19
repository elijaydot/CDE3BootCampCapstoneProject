-- The commission contract that was in force on the day the order was placed
-- (contracts are versioned: SCD2 range join on the order date)
with joined as (
    select
        o.order_id,
        c.contract_id,
        c.commission_pct,
        c.commission_rate,
        c.effective_from,
        row_number() over (partition by o.order_id order by c.effective_from desc) as _rn
    from {{ ref('stg_orders') }} as o
    left join {{ ref('stg_restaurant_commission_contracts') }} as c
        on  c.restaurant_id = o.restaurant_id
        and o.placed_at::date between c.effective_from and c.effective_to
)
select order_id, contract_id, commission_pct, commission_rate
from joined
where _rn = 1
