"""Print the headline numbers from the marts: a quick sanity check and the raw
material for the README, the presentation and the insights."""

from cdebite.config import redshift_connection


def show(cur, title, sql):
    print(f"\n=== {title}")
    cur.execute(sql)
    cols = [d[0] for d in cur.description]
    rows = cur.fetchall()
    print(" | ".join(cols))
    for r in rows:
        print(" | ".join("" if v is None else str(v) for v in r))


conn = redshift_connection()
cur = conn.cursor()

show(
    cur,
    "1. Reconciliation: raw -> staging -> core",
    "select entity, raw_rows, staging_rows, duplicates_removed, core_rows, core_matches_staging "
    "from marts.mart_pipeline_reconciliation order by entity",
)

show(
    cur,
    "2. Data issues found (quarantine view)",
    "select issue_type, count(*) as orders from marts.dq_order_issues group by 1 order by 2 desc",
)

show(
    cur,
    "3. Profitability by city (delivered + paid orders)",
    "select city, count(*) as orders, round(sum(contribution_margin),2) as total_margin, "
    "round(avg(contribution_margin),2) as avg_margin_per_order, "
    "round(avg(courier_cost),2) as avg_courier_cost "
    "from marts.mart_order_profitability where is_revenue_order group by 1 order by 3 desc",
)

show(
    cur,
    "4. Profitability by cuisine",
    "select cuisine_type, count(*) as orders, round(sum(contribution_margin),2) as total_margin, "
    "round(avg(contribution_margin),2) as avg_margin_per_order "
    "from marts.mart_order_profitability where is_revenue_order group by 1 order by 3 desc",
)

show(
    cur,
    "5. Lateness: peak vs off-peak",
    "select is_peak_hour, sum(orders_delivered) as delivered, sum(orders_late) as late, "
    "round(sum(orders_late)::decimal(12,4)/nullif(sum(orders_delivered),0),4) as late_rate, "
    "sum(orders_cancelled) as cancelled, "
    "round(sum(orders_cancelled)::decimal(12,4)/nullif(sum(orders_placed),0),4) as cancel_rate "
    "from marts.mart_delivery_performance group by 1",
)

show(
    cur,
    "6. What makes late orders late?",
    "select sum(late_due_to_restaurant) as restaurant_prep, "
    "sum(late_due_to_courier_transit) as courier_transit, "
    "sum(late_due_to_dispatch_wait) as dispatch_wait, "
    "sum(orders_without_shift_coverage) as orders_without_shift "
    "from marts.mart_delivery_performance",
)

show(
    cur,
    "7. Lateness by city",
    "select city, sum(orders_delivered) as delivered, sum(orders_late) as late, "
    "round(sum(orders_late)::decimal(12,4)/nullif(sum(orders_delivered),0),4) as late_rate "
    "from marts.mart_delivery_performance group by 1 order by 4 desc",
)

show(
    cur,
    "8. Promo codes",
    "select promo_code, discount_type, discount_value, redemptions, distinct_users, "
    "repeat_user_rate, came_back_rate, total_discount_given, total_contribution_margin, "
    "margin_per_redemption from marts.mart_promo_performance order by redemptions desc",
)

show(
    cur,
    "9. Funnel (all time)",
    "select sum(sessions_app_opened) as opened, sum(sessions_restaurant_viewed) as viewed, "
    "sum(sessions_item_added) as added, sum(sessions_checkout_started) as checkout, "
    "sum(sessions_order_placed) as ordered from marts.mart_funnel_daily",
)

show(
    cur,
    "10. Funnel by device",
    "select device_platform, sum(sessions_app_opened) as opened, "
    "sum(sessions_order_placed) as ordered, "
    "round(sum(sessions_order_placed)::decimal(12,4)/nullif(sum(sessions_app_opened),0),4) as conversion "
    "from marts.mart_funnel_daily group by 1 order by 4 desc",
)

show(
    cur,
    "11. Labour economics (all paid shifts vs orders delivered)",
    "select round(sum(shift_pay),0) as shift_pay, round(sum(idle_pay),0) as idle_pay, "
    "sum(shifts) as shifts, sum(empty_shifts) as empty_shifts, round(sum(paid_hours),0) as paid_hours, "
    "sum(delivered_orders) as delivered, "
    "round(sum(delivered_orders)::decimal(12,4)/nullif(sum(paid_hours),0),3) as orders_per_paid_hour, "
    "round(sum(shift_pay)/nullif(sum(delivered_orders),0),2) as shift_pay_per_order, "
    "round(sum(margin_before_courier_cost),0) as margin_before_courier_cost, "
    "round(sum(margin_after_all_shift_pay),0) as margin_after_all_shift_pay "
    "from marts.mart_labour_economics",
)

show(
    cur,
    "12. Labour economics by city",
    "select city, sum(shifts) as shifts, sum(empty_shifts) as empty_shifts, "
    "round(sum(idle_pay),0) as idle_pay, sum(delivered_orders) as delivered, "
    "round(sum(delivered_orders)::decimal(12,4)/nullif(sum(paid_hours),0),3) as orders_per_paid_hour, "
    "round(sum(margin_after_all_shift_pay),0) as margin_after_all_shift_pay "
    "from marts.mart_labour_economics group by 1 order by 7",
)

conn.close()
