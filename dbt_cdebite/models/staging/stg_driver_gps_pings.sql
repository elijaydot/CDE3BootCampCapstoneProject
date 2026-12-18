select
    ping_id,
    courier_id,
    order_id,
    {{ utc_ts('ping_timestamp') }}              as ping_timestamp,
    {{ utc_ts('received_at') }}                 as received_at,
    {{ to_num('latitude', 10, 6) }}             as latitude,
    {{ to_num('longitude', 10, 6) }}            as longitude,
    {{ to_num('speed_kmh', 8, 2) }}             as speed_kmh,
    {{ to_num('heading_deg', 6, 1) }}           as heading_deg,
    {{ to_num('accuracy_m', 8, 1) }}            as accuracy_m,
    lower(trim(courier_status))                 as courier_status,
    {{ to_int('battery_pct') }}                 as battery_pct
from {{ latest_per_key(source('raw', 'driver_gps_pings'), 'ping_id', 'received_at desc, _loaded_at desc') }}
where _rn = 1