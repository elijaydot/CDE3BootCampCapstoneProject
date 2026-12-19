select
    ping_id,
    courier_id,
    order_id,
    ping_timestamp,
    received_at,
    latitude,
    longitude,
    speed_kmh,
    accuracy_m,
    courier_status,
    battery_pct
from {{ ref('stg_driver_gps_pings') }}
