select
    event_id,
    session_id,
    user_id,
    order_id,
    restaurant_id,
    event_name,
    event_timestamp,
    event_timestamp::date   as event_date,
    ingested_at,
    promo_code,
    device_platform,
    app_version,
    city,
    cart_value,
    item_count
from {{ ref('stg_app_events') }}
