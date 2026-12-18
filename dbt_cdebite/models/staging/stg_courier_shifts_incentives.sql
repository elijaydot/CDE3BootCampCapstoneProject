select
    shift_id,
    courier_id,
    trim(city)                                  as city,
    lower(trim(vehicle_type))                   as vehicle_type,
    {{ lisbon_to_utc('shift_start_ts') }}       as shift_start_utc,
    {{ lisbon_to_utc('shift_end_ts') }}         as shift_end_utc,
    {{ to_num('base_hourly_rate') }}            as base_hourly_rate,
    {{ to_num('peak_bonus_per_order') }}        as peak_bonus_per_order
from {{ latest_per_key(source('raw', 'courier_shifts_incentives'), 'shift_id', '_loaded_at desc') }}
where _rn = 1