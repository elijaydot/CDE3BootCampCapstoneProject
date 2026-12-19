-- Pain point 3b: "Where do users drop off between opening the app and ordering?"
-- Grain: day x device x app version x city. Counts distinct SESSIONS reaching each step.
with steps as (
    select
        event_date,
        device_platform,
        app_version,
        city,
        count(distinct case when event_name = 'app_opened'        then session_id end) as sessions_app_opened,
        count(distinct case when event_name = 'restaurant_viewed' then session_id end) as sessions_restaurant_viewed,
        count(distinct case when event_name = 'item_added'        then session_id end) as sessions_item_added,
        count(distinct case when event_name = 'checkout_started'  then session_id end) as sessions_checkout_started,
        count(distinct case when event_name = 'order_placed'      then session_id end) as sessions_order_placed
    from {{ ref('fct_app_events') }}
    group by 1, 2, 3, 4
)
select
    *,
    round(sessions_restaurant_viewed::decimal(12,4) / nullif(sessions_app_opened, 0), 4)        as view_rate,
    round(sessions_item_added::decimal(12,4)        / nullif(sessions_restaurant_viewed, 0), 4) as add_to_cart_rate,
    round(sessions_checkout_started::decimal(12,4)  / nullif(sessions_item_added, 0), 4)        as checkout_rate,
    round(sessions_order_placed::decimal(12,4)      / nullif(sessions_checkout_started, 0), 4)  as order_rate,
    round(sessions_order_placed::decimal(12,4)      / nullif(sessions_app_opened, 0), 4)        as overall_conversion
from steps
