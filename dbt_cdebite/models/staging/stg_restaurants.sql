select
    restaurant_id,
    trim(restaurant_name)                       as restaurant_name,
    trim(cuisine_type)                          as cuisine_type,
    trim(city)                                  as city,
    trim(street_address)                        as street_address,
    {{ to_num('latitude', 10, 6) }}             as latitude,
    {{ to_num('longitude', 10, 6) }}            as longitude,
    {{ to_int('avg_prep_time_mins') }}          as avg_prep_time_mins,
    (lower(trim(is_active)) = 'true')           as is_active,
    {{ utc_ts('created_at') }}                  as created_at,
    {{ utc_ts('updated_at') }}                  as updated_at
from {{ latest_per_key(source('raw', 'restaurants'), 'restaurant_id', 'updated_at desc, _loaded_at desc') }}
where _rn = 1