select
    courier_id,
    trim(full_name)                 as full_name,
    trim(phone_number)              as phone_number,
    trim(city)                      as city,
    lower(trim(vehicle_type))       as vehicle_type,
    {{ utc_ts('created_at') }}      as created_at
from {{ latest_per_key(source('raw', 'couriers'), 'courier_id', '_loaded_at desc') }}
where _rn = 1