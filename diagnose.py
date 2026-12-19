from cdebite.config import redshift_connection


def show(cur, title, sql):
    print(f"\n=== {title}")
    cur.execute(sql)
    cols = [d[0] for d in cur.description]
    print(" | ".join(cols))
    for r in cur.fetchall():
        print(" | ".join("" if v is None else str(v) for v in r))


conn = redshift_connection()
cur = conn.cursor()

parts = []
for col in ["wait_to_prepare_min", "prep_min", "transit_min", "total_delivery_min"]:
    parts.append(
        f"select '{col}' as metric, min({col}) as lo, "
        f"round(percentile_cont(0.1) within group (order by {col}),1) as p10, "
        f"round(percentile_cont(0.5) within group (order by {col}),1) as p50, "
        f"round(percentile_cont(0.9) within group (order by {col}),1) as p90, "
        f"max({col}) as hi, round(avg({col}::decimal(10,2)),1) as mean "
        "from core.fct_orders where order_status = 'delivered'"
    )
show(cur, "A1. Stage durations of delivered orders (minutes)", " union all ".join(parts))

show(
    cur,
    "A2. Does actual prep time follow the restaurant's average prep time?",
    "select avg_prep_time_mins, count(*) as orders, "
    "round(avg(prep_min::decimal(10,2)),1) as avg_actual_prep, "
    "round(avg(total_delivery_min::decimal(10,2)),1) as avg_total "
    "from core.fct_orders where order_status = 'delivered' group by 1 order by 1",
)

show(
    cur,
    "B. How many orders are 'late' under different rules?",
    "select count(*) as delivered, "
    "sum(case when total_delivery_min > 45 then 1 else 0 end) as over_45, "
    "sum(case when total_delivery_min > 50 then 1 else 0 end) as over_50, "
    "sum(case when total_delivery_min > 60 then 1 else 0 end) as over_60, "
    "sum(case when total_delivery_min > 75 then 1 else 0 end) as over_75, "
    "sum(case when prep_min > avg_prep_time_mins + 10 then 1 else 0 end) as prep_over_avg_plus10, "
    "sum(case when total_delivery_min > avg_prep_time_mins + 30 then 1 else 0 end) as current_rule "
    "from core.fct_orders where order_status = 'delivered'",
)

show(
    cur,
    "C1. Shift economics",
    "select count(*) as shifts, round(sum(shift_hours),0) as hours, "
    "round(sum(base_pay),0) as base_pay_total, "
    "sum(case when orders_in_shift = 0 then 1 else 0 end) as shifts_with_no_orders, "
    "round(sum(case when orders_in_shift = 0 then base_pay else 0 end),0) as idle_pay, "
    "round(avg(orders_in_shift::decimal(10,2)),2) as avg_orders_per_shift "
    "from intermediate.int_shift_costs",
)

show(
    cur,
    "C2. Shift coverage: by time overlap vs by same day",
    "with o as (select order_id, courier_id, placed_at::date as d from core.fct_orders "
    "where courier_id is not null), "
    "s as (select distinct courier_id, shift_start_utc::date as d from intermediate.int_shift_costs) "
    "select count(*) as orders_with_courier, "
    "sum(case when s.courier_id is not null then 1 else 0 end) as courier_had_a_shift_that_day, "
    "(select sum(case when has_shift_coverage then 1 else 0 end) from core.fct_orders "
    " where courier_id is not null) as inside_shift_hours "
    "from o left join s on s.courier_id = o.courier_id and s.d = o.d",
)

show(
    cur,
    "D1. Promo discounts: applied vs campaign rule",
    "select promo_code, count(*) as n, round(avg(discount_amount),2) as avg_applied, "
    "min(discount_amount) as lo, max(discount_amount) as hi, "
    "round(avg(expected_discount_amount),2) as avg_expected, "
    "round(avg(discount_amount / nullif(subtotal_amount,0)),3) as avg_share_of_subtotal, "
    "sum(case when abs(discount_amount - expected_discount_amount) <= 0.01 then 1 else 0 end) as matches_rule "
    "from core.fct_orders where promo_code is not null group by 1 order by 1",
)

show(
    cur,
    "D2. Most common discount amounts on promo orders",
    "select discount_amount, count(*) as orders from core.fct_orders "
    "where promo_code is not null group by 1 order by 2 desc limit 6",
)

show(
    cur,
    "D3. Discounts on orders WITHOUT a promo code",
    "select count(*) as orders, round(sum(discount_amount),2) as total_discount "
    "from core.fct_orders where promo_code is null and discount_amount > 0",
)

show(
    cur,
    "E. Payment failures by method",
    "select payment_method, count(*) as attempts, "
    "sum(case when payment_status = 'failed' then 1 else 0 end) as failed, "
    "round(sum(case when payment_status = 'failed' then 1 else 0 end)::decimal(12,4)/count(*),4) as fail_rate "
    "from core.fct_payments group by 1 order by 4 desc",
)

show(
    cur,
    "F1. Refund tickets by reason and status",
    "select reason, status, count(*) as tickets, round(sum(refund_amount),2) as total "
    "from core.fct_refunds group by 1, 2 order by 1, 2",
)

show(
    cur,
    "F2. Are late orders refunded more often?",
    "select is_late, count(*) as orders, "
    "sum(case when refund_tickets > 0 then 1 else 0 end) as refunded "
    "from core.fct_orders where order_status = 'delivered' group by 1",
)

conn.close()
