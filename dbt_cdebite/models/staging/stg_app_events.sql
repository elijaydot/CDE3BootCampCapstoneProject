select
    event_id,
    session_id,
    user_id,
    order_id,
    restaurant_id,
    lower(trim(event_name))                     as event_name,
    {{ utc_ts('event_timestamp') }}             as event_timestamp,
    {{ utc_ts('ingested_at') }}                 as ingested_at,
    {{ clean_promo('promo_code') }}             as promo_code,
    lower(trim(device_platform))                as device_platform,
    app_version,
    trim(city)                                  as city,
    event_properties,
    {{ to_num("json_extract_path_text(event_properties, 'cart_value', true)") }}  as cart_value,
    {{ to_int("json_extract_path_text(event_properties, 'item_count', true)") }}  as item_count
from {{ latest_per_key(source('raw', 'app_events'), 'event_id', '_loaded_at desc') }}
where _rn = 1